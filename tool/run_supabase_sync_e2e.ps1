param(
    [string]$AvdName = 'Pixel_10_Pro',
    [int]$CanonicalPort = 5554,
    [int]$TestPort = 5556,
    [int]$BootTimeoutSeconds = 300,
    [string]$DefinesFile = '.vscode/supabase.test.env.json'
)

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$sdkRoot = if ($env:ANDROID_SDK_ROOT) {
    $env:ANDROID_SDK_ROOT
} elseif ($env:ANDROID_HOME) {
    $env:ANDROID_HOME
} else {
    Join-Path $env:LOCALAPPDATA 'Android\Sdk'
}
$adb = Join-Path $sdkRoot 'platform-tools\adb.exe'
$emulator = Join-Path $sdkRoot 'emulator\emulator.exe'
$canonicalSerial = "emulator-$CanonicalPort"
$testSerial = "emulator-$TestPort"
$definesFile = Join-Path $repoRoot $DefinesFile
$emulatorProcess = $null
$testStarted = $false
$runId = Get-Date -Format 'yyyyMMdd-HHmmss'
$emulatorStdout = Join-Path $env:TEMP "suelosar-$TestPort-$runId.stdout.log"
$emulatorStderr = Join-Path $env:TEMP "suelosar-$TestPort-$runId.stderr.log"

function Invoke-Adb {
    param([Parameter(Mandatory)][string[]]$Arguments)
    $previousErrorActionPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $output = & $adb @Arguments 2>$null
        return [pscustomobject]@{
            ExitCode = $LASTEXITCODE
            Output = ($output -join "`n").Trim()
        }
    } finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }
}

if (-not (Test-Path -LiteralPath $adb -PathType Leaf)) {
    throw "No se encontró adb en el SDK configurado: $adb"
}
if (-not (Test-Path -LiteralPath $emulator -PathType Leaf)) {
    throw "No se encontró Android Emulator en el SDK configurado: $emulator"
}
if (-not (Test-Path -LiteralPath $definesFile -PathType Leaf)) {
    throw "Falta el archivo de defines aislado para testing: $DefinesFile"
}
$testConfig = Get-Content -Raw -LiteralPath $definesFile | ConvertFrom-Json
if (-not $testConfig.SUPABASE_URL) {
    throw 'El archivo de defines de testing no contiene SUPABASE_URL.'
}
$testUri = [Uri]$testConfig.SUPABASE_URL
if ($testUri.Host -notin @('localhost', '127.0.0.1', '::1', '10.0.2.2') -or
    $testUri.Port -ne 54321) {
    throw 'Se rechazó un endpoint no local. El runner no puede escribir en Supabase hospedado.'
}

$avds = @(& $emulator -list-avds)
if ($LASTEXITCODE -ne 0 -or $AvdName -notin $avds) {
    throw "El AVD existente '$AvdName' no está disponible. No se crea otro AVD."
}

$canonicalState = Invoke-Adb @('-s', $canonicalSerial, 'get-state')
if ($canonicalState.ExitCode -ne 0 -or $canonicalState.Output -ne 'device') {
    throw "Iniciá el AVD canónico en $canonicalSerial y volvé a ejecutar este script."
}
$canonicalName = (Invoke-Adb @('-s', $canonicalSerial, 'emu', 'avd', 'name')).Output.Split("`n")[0].Trim()
if ($canonicalName -ne $AvdName) {
    throw "El dispositivo $canonicalSerial corresponde a '$canonicalName', no a '$AvdName'."
}

$connected = @((Invoke-Adb @('devices')).Output -split "`n" | ForEach-Object { ($_ -split '\s+')[0] })
if ($testSerial -in $connected) {
    throw "$testSerial ya existe; no se conecta ni termina una instancia ajena."
}

$canonicalAppBefore = (Invoke-Adb @('-s', $canonicalSerial, 'shell', 'pm', 'path', 'ar.com.suelosar')).Output
Write-Output "AVD canónico protegido: $AvdName ($canonicalSerial)."
Write-Output "El E2E correrá en un overlay de solo lectura: $testSerial."
Write-Output 'Backend aceptado: Supabase local de testing (puerto 54321).'
Write-Output 'El contenido de defines no se imprime.'

try {
    $arguments = @(
        '-avd', $AvdName,
        '-port', "$TestPort",
        '-read-only',
        '-no-snapshot-save'
    )
    $emulatorProcess = Start-Process `
        -FilePath $emulator `
        -ArgumentList $arguments `
        -WindowStyle Hidden `
        -PassThru `
        -RedirectStandardOutput $emulatorStdout `
        -RedirectStandardError $emulatorStderr
    $testStarted = $true

    $deadline = (Get-Date).AddSeconds($BootTimeoutSeconds)
    do {
        Start-Sleep -Seconds 3
        $state = Invoke-Adb @('-s', $testSerial, 'get-state')
        if ($state.ExitCode -eq 0 -and $state.Output -eq 'device') { break }
        if ($emulatorProcess.HasExited) {
            $details = if (Test-Path -LiteralPath $emulatorStderr) {
                (Get-Content -LiteralPath $emulatorStderr -Tail 20) -join "`n"
            } else { 'No se generó log stderr.' }
            throw "La instancia de prueba cerró antes de iniciar (exit $($emulatorProcess.ExitCode)). $details"
        }
    } while ((Get-Date) -lt $deadline)

    if ($state.Output -ne 'device') {
        throw "El AVD de prueba no inició dentro de $BootTimeoutSeconds segundos."
    }
    $testName = (Invoke-Adb @('-s', $testSerial, 'emu', 'avd', 'name')).Output.Split("`n")[0].Trim()
    if ($testName -ne $AvdName) {
        throw "La instancia de prueba reportó AVD '$testName', se esperaba '$AvdName'."
    }
    $booted = (Invoke-Adb @('-s', $testSerial, 'shell', 'getprop', 'sys.boot_completed')).Output
    if ($booted -ne '1') {
        throw 'Android todavía no terminó el arranque; se cancela sin lanzar flutter drive.'
    }
    Push-Location $repoRoot
    try {
        & flutter drive `
            -d $testSerial `
            --driver=test_driver/integration_test.dart `
            --target=integration_test/supabase_sync_e2e_test.dart `
            --flavor prod `
            --dart-define=SUelosAR_SYNC_E2E_TEST=true `
            "--dart-define-from-file=$definesFile"
        $testExitCode = $LASTEXITCODE
    } finally {
        Pop-Location
    }
    if ($testExitCode -ne 0) {
        throw "La prueba E2E falló con código $testExitCode. El AVD canónico sigue aislado."
    }
} finally {
    if ($testStarted) {
        $null = Invoke-Adb @('-s', $testSerial, 'emu', 'kill')
        $shutdownDeadline = (Get-Date).AddSeconds(45)
        do {
            Start-Sleep -Seconds 2
            $testState = Invoke-Adb @('-s', $testSerial, 'get-state')
        } while ($testState.ExitCode -eq 0 -and (Get-Date) -lt $shutdownDeadline)
    }
    if ($emulatorProcess -and -not $emulatorProcess.HasExited) {
        $emulatorProcess.Refresh()
        if (-not $emulatorProcess.HasExited) {
            Stop-Process -Id $emulatorProcess.Id -ErrorAction SilentlyContinue
            $emulatorProcess.WaitForExit(10000) | Out-Null
        }
    }

    $canonicalStateAfter = Invoke-Adb @('-s', $canonicalSerial, 'get-state')
    $canonicalNameAfter = (Invoke-Adb @('-s', $canonicalSerial, 'emu', 'avd', 'name')).Output.Split("`n")[0].Trim()
    $canonicalAppAfter = (Invoke-Adb @('-s', $canonicalSerial, 'shell', 'pm', 'path', 'ar.com.suelosar')).Output
    if ($canonicalStateAfter.Output -ne 'device' -or $canonicalNameAfter -ne $AvdName) {
        throw 'No se pudo confirmar el estado del AVD canónico después del E2E.'
    }
    if ($canonicalAppBefore -ne $canonicalAppAfter) {
        throw 'Cambió la instalación del paquete en el AVD canónico; revisar antes de continuar.'
    }
    Write-Output 'Verificación final: AVD canónico e instalación sin cambios.'
    Write-Output 'El overlay de prueba se cerró sin guardar cambios en el AVD.'
}
