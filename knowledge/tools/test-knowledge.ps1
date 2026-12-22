# Pruebas del validador con fixtures en una carpeta temporal propia. No toca el repositorio.
$ErrorActionPreference = 'Stop'
$script = Join-Path $PSScriptRoot 'knowledge.ps1'
$temp = Join-Path ([System.IO.Path]::GetTempPath()) ('knowledge-test-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force (Join-Path $temp 'knowledge') | Out-Null
$utf8 = New-Object System.Text.UTF8Encoding($false)
$script:failed = 0

function Set-Fixture([string]$Catalog, [string]$Index) {
    [System.IO.File]::WriteAllText((Join-Path $temp 'knowledge\catalog.yaml'), $Catalog, $utf8)
    [System.IO.File]::WriteAllText((Join-Path $temp 'knowledge\INDEX.md'), $Index, $utf8)
}

function Assert-Run([string]$Name, [int]$Expected, [string]$Pattern, [string[]]$Arguments) {
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $output = (& powershell -NoProfile -ExecutionPolicy Bypass -File $script @Arguments -Root $temp) -join "`n"
    $code = $LASTEXITCODE
    $ErrorActionPreference = $previous
    if ($code -eq $Expected -and $output -match $Pattern) { Write-Output "OK    $Name" }
    else { Write-Output "FALLA $Name (codigo $code)`n$output"; $script:failed++ }
}

$index = "# Indice de prueba`n`nTexto suficiente para no considerarse vacio. Palabra clave: cartografia de prueba para la busqueda local.`n"
$good = @"
schema_version: 1
documents:
  - id: idx
    path: knowledge/INDEX.md
    title: "Indice"
    category: general
    status: VERIFIED
    last_verified: "2020-01-01"
    summary: "Indice"
    sources: [knowledge/INDEX.md]
"@

try {
    Set-Fixture $good $index
    Assert-Run 'catalogo valido' 0 'errores: 0' @('validate')
    Assert-Run 'status agrupa por estado' 0 'VERIFIED: 1' @('status')
    Assert-Run 'index agrupa por categoria' 0 '== general \(1\)' @('index')
    Assert-Run 'busqueda sin acentos' 0 'knowledge/INDEX\.md' @('search', 'cartograf' + [char]0x00ED + 'a')
    Assert-Run 'busqueda sin resultados' 0 'Sin resultados' @('search', 'inexistente-zzz')

    $duplicate = $good + "`n  - id: idx`n    path: knowledge/no-existe.md`n    title: `"Otro`"`n    category: general`n    status: INVENTADO`n    summary: `"x`"`n"
    Set-Fixture $duplicate $index
    Assert-Run 'id duplicado' 1 'ID duplicado' @('validate')
    Assert-Run 'estado invalido' 1 'estado invalido' @('validate')
    Assert-Run 'ruta inexistente' 1 'ruta inexistente' @('validate')

    Set-Fixture ($good -replace '    sources: \[knowledge/INDEX.md\]', '') $index
    Assert-Run 'VERIFIED sin fuentes' 1 'VERIFIED sin sources' @('validate')

    Set-Fixture ($good -replace 'sources: \[knowledge/INDEX.md\]', 'sources: [../fuera.md]') $index
    Assert-Run 'ruta que escapa del repositorio' 1 'ruta insegura' @('validate')

    Set-Fixture ($good -replace '2020-01-01', '2999-01-01') $index
    Assert-Run 'fecha futura' 1 'futura' @('validate')

    Set-Fixture $good ($index + "[roto](nada.md)`n")
    Assert-Run 'enlace roto' 1 'enlace roto' @('validate')

    Set-Fixture ($good + "`n    tags:`n      - a`n") $index
    Assert-Run 'formato no admitido' 1 'catalog\.yaml linea' @('validate')
}
finally {
    # La carpeta tiene un GUID y fue creada arriba por este script.
    Remove-Item -LiteralPath $temp -Recurse -Force
}

Write-Output "Fallas: $script:failed"
if ($script:failed -gt 0) { exit 1 }
