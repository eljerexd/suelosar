# Comprueba que un artefacto de build se haya escrito en esta ejecucion y
# muestra sus datos. No borra ni modifica nada.
param(
    [Parameter(Mandatory = $true)][string]$Path,
    [Parameter(Mandatory = $true)][long]$SinceTicks,
    [switch]$WarnOnly
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path -LiteralPath $Path)) {
    Write-Host "ERROR: no se encontro el artefacto esperado: $Path"
    exit 1
}

$file = Get-Item -LiteralPath $Path
Write-Host "Artefacto: $($file.FullName)"
Write-Host "Fecha:     $($file.LastWriteTime)"
Write-Host "Tamano:    $($file.Length) bytes"
Write-Host "SHA-256:   $((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash)"

if ($file.LastWriteTimeUtc.Ticks -lt $SinceTicks) {
    if ($WarnOnly) {
        Write-Host "AVISO: este archivo es anterior a esta compilacion. Si el codigo cambio, no distribuirlo."
        exit 0
    }
    Write-Host "ERROR: este archivo es anterior a esta compilacion. No distribuirlo."
    exit 1
}
exit 0
