param(
    [string]$OutputDirectory,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$definesPath = Join-Path $repoRoot '.vscode\supabase.hostedqa.env.json'
$productionProjectRef = 'ldmnlgeqcriebrwhrgdl'

if (-not (Test-Path -LiteralPath $definesPath -PathType Leaf)) {
    throw 'Falta .vscode/supabase.hostedqa.env.json. Crear este archivo local solo con URL, project ref y publishable key del proyecto QA dedicado.'
}

try {
    $defines = Get-Content -Raw -LiteralPath $definesPath | ConvertFrom-Json
} catch {
    throw 'El archivo local de defines HostedQA no es JSON valido.'
}

$projectRef = [string]$defines.SUPABASE_QA_PROJECT_REF
$projectUrl = [string]$defines.SUPABASE_URL
$publishableKey = [string]$defines.SUPABASE_PUBLISHABLE_KEY
if ($projectRef -notmatch '^[a-z0-9]{20}$') {
    throw 'SUPABASE_QA_PROJECT_REF debe ser la referencia de 20 caracteres del proyecto QA.'
}
if ($projectRef -eq $productionProjectRef) {
    throw 'Build bloqueado: la referencia indicada es el proyecto productivo.'
}
if (-not $publishableKey.StartsWith('sb_publishable_', [StringComparison]::Ordinal)) {
    throw 'Build bloqueado: se requiere una clave sb_publishable_; las claves secretas y anon legacy no se aceptan.'
}

$uri = $null
if (-not [Uri]::TryCreate($projectUrl, [UriKind]::Absolute, [ref]$uri) -or
    $uri.Scheme -ne 'https' -or
    $uri.Host -ne "$projectRef.supabase.co" -or
    $uri.UserInfo -or
    ($uri.AbsolutePath -ne '/' -and $uri.AbsolutePath -ne '') -or
    $uri.Query -or $uri.Fragment) {
    throw 'Build bloqueado: SUPABASE_URL no coincide con SUPABASE_QA_PROJECT_REF.'
}

$flutterCommand = Get-Command flutter -ErrorAction SilentlyContinue
if (-not $flutterCommand) {
    throw 'No se encontro Flutter en PATH.'
}

if ([string]::IsNullOrWhiteSpace($OutputDirectory)) {
    $OutputDirectory = Join-Path 'D:\' ('SuelosAR_HostedSyncQA_Write_' + (Get-Date -Format 'yyyyMMdd_HHmmss'))
}
$OutputDirectory = [IO.Path]::GetFullPath($OutputDirectory)
if (Test-Path -LiteralPath $OutputDirectory) {
    throw "La salida ya existe; se preserva sin cambios: $OutputDirectory"
}

$apkPath = Join-Path $OutputDirectory 'app\outputs\flutter-apk\app-hostedQaSync-debug.apk'
$flutterArgs = @(
    'build', 'apk', '--debug', '--flavor', 'hostedQaSync',
    '--target', 'lib/sync_hosted_qa_sync_main.dart',
    "--dart-define-from-file=$definesPath",
    "--build-dir=$OutputDirectory"
)

Write-Output "Repo: $repoRoot"
Write-Output "QA project ref: $projectRef"
Write-Output "Output: $apkPath"
Write-Output "Command: flutter $($flutterArgs -join ' ')"
Write-Output 'Environment values are not printed.'
if ($DryRun) { return }

Push-Location $repoRoot
try {
    & $flutterCommand.Source @flutterArgs
    if ($LASTEXITCODE -ne 0) {
        throw "Flutter termino con codigo $LASTEXITCODE."
    }
} finally {
    Pop-Location
}

if (-not (Test-Path -LiteralPath $apkPath -PathType Leaf)) {
    throw 'Flutter informo exito pero no se encontro el APK esperado.'
}

$sdkRoots = @($env:ANDROID_SDK_ROOT, $env:ANDROID_HOME, (Join-Path $env:LOCALAPPDATA 'Android\Sdk')) |
    Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
$aapt = $null
foreach ($sdkRoot in $sdkRoots) {
    $buildToolsPath = Join-Path $sdkRoot 'build-tools'
    if (-not (Test-Path -LiteralPath $buildToolsPath)) { continue }
    $aapt = Get-ChildItem -LiteralPath $buildToolsPath -Directory |
        Sort-Object { try { [version]$_.Name } catch { [version]'0.0' } } -Descending |
        ForEach-Object { Join-Path $_.FullName 'aapt.exe' } |
        Where-Object { Test-Path -LiteralPath $_ } |
        Select-Object -First 1
    if ($aapt) { break }
}
if (-not $aapt) { throw 'No se encontro aapt.exe para verificar el package ID del APK.' }
$badging = & $aapt dump badging $apkPath
if ($LASTEXITCODE -ne 0 -or ($badging -join "`n") -notmatch "package: name='ar\.com\.suelosar\.hostedqasynctest'") {
    throw 'El APK no tiene el application ID QA esperado.'
}

$artifact = Get-Item -LiteralPath $apkPath
$sha256 = (Get-FileHash -Algorithm SHA256 -LiteralPath $apkPath).Hash
Write-Output "Verified package: ar.com.suelosar.hostedqasynctest"
Write-Output "APK bytes: $($artifact.Length)"
Write-Output "APK SHA-256: $sha256"
Write-Output "APK path: $apkPath"
