param(
    [switch]$Apply
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$definesPath = Join-Path $repoRoot '.vscode\supabase.hostedqa.env.json'
$productionProjectRef = 'ldmnlgeqcriebrwhrgdl'

if (-not (Test-Path -LiteralPath $definesPath -PathType Leaf)) {
    throw 'Falta .vscode/supabase.hostedqa.env.json.'
}
try {
    $defines = Get-Content -Raw -LiteralPath $definesPath | ConvertFrom-Json
} catch {
    throw 'El archivo local de defines HostedQA no es JSON valido.'
}

$projectRef = [string]$defines.SUPABASE_QA_PROJECT_REF
$projectUrl = [string]$defines.SUPABASE_URL
$publishableKey = [string]$defines.SUPABASE_PUBLISHABLE_KEY
if ($projectRef -notmatch '^[a-z0-9]{20}$' -or
    $projectRef -eq $productionProjectRef -or
    -not $publishableKey.StartsWith('sb_publishable_', [StringComparison]::Ordinal)) {
    throw 'Migracion bloqueada: ref productivo/invalido o falta una clave publishable QA.'
}
$uri = $null
if (-not [Uri]::TryCreate($projectUrl, [UriKind]::Absolute, [ref]$uri) -or
    $uri.Scheme -ne 'https' -or
    $uri.Host -ne "$projectRef.supabase.co" -or
    $uri.UserInfo -or
    ($uri.AbsolutePath -ne '/' -and $uri.AbsolutePath -ne '') -or
    $uri.Query -or $uri.Fragment) {
    throw 'Migracion bloqueada: URL y ref no identifican el mismo proyecto Supabase QA.'
}

$supabase = Get-Command supabase -ErrorAction SilentlyContinue
if (-not $supabase) {
    throw 'Supabase CLI no esta instalado/en PATH. Instalarlo desde la documentacion oficial y autenticarlo con supabase login.'
}

Push-Location $repoRoot
try {
    Write-Output "Target QA project ref: $projectRef"
    Write-Output 'Running read-only migration preview; no schema changes are applied.'
    & $supabase.Source 'db' 'push' '--dry-run' "--remote=$projectRef"
    if ($LASTEXITCODE -ne 0) {
        throw "Supabase CLI dry-run termino con codigo $LASTEXITCODE. No se aplicaron cambios."
    }

    if (-not $Apply) {
        Write-Output 'Dry-run complete. Re-run with -Apply only after reviewing the target and migration list.'
        return
    }

    $confirmation = Read-Host "Para aplicar SOLO al QA nuevo, escribi exactamente $projectRef"
    if ($confirmation -cne $projectRef) {
        throw 'Confirmacion distinta; no se aplicaron migraciones.'
    }

    & $supabase.Source 'db' 'push' "--remote=$projectRef"
    if ($LASTEXITCODE -ne 0) {
        throw "Supabase CLI db push termino con codigo $LASTEXITCODE. Revisar el historial antes de reintentar."
    }
} finally {
    Pop-Location
}
