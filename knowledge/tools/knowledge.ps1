# Busqueda e integridad de la base de conocimiento. Solo lectura.
# Sin acentos en este archivo: Windows PowerShell 5.1 lee scripts sin BOM como ANSI.
param(
    [Parameter(Position = 0)][string]$Command = 'help',
    [Parameter(Position = 1, ValueFromRemainingArguments = $true)][string[]]$Terms,
    [string]$Category,
    [string]$Tag,
    [string]$Root
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

if (-not $Root) { $Root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot) }
$Root = (Resolve-Path -LiteralPath $Root).Path.TrimEnd('\')
$CatalogPath = Join-Path $Root 'knowledge\catalog.yaml'
$IndexPath = Join-Path $Root 'knowledge\INDEX.md'
$States = @('VERIFIED', 'UNVERIFIED', 'HISTORICAL', 'PENDING', 'CONFLICT', 'PROPOSED')

function Read-Text([string]$Path) {
    [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
}

function ConvertFrom-Scalar([string]$Value) {
    $v = $Value.Trim()
    if ($v.Length -ge 2 -and (($v[0] -eq '"' -and $v[-1] -eq '"') -or ($v[0] -eq "'" -and $v[-1] -eq "'"))) {
        return $v.Substring(1, $v.Length - 2)
    }
    return $v
}

# Subconjunto de YAML: "documents:" con entradas "- id:" y listas en linea [a, b].
function Read-Catalog {
    if (-not (Test-Path -LiteralPath $CatalogPath)) { throw "No existe el catalogo: $CatalogPath" }
    $docs = New-Object System.Collections.ArrayList
    $current = $null
    $number = 0
    foreach ($line in [System.IO.File]::ReadAllLines($CatalogPath, [System.Text.Encoding]::UTF8)) {
        $number++
        if ($line -match '^\s*(#.*)?$' -or $line -match '^(schema_version|documents):') { continue }
        if ($line -match '^  - ([a-z_]+):\s*(.*)$') {
            $current = @{}
            [void]$docs.Add($current)
        }
        elseif (-not ($line -match '^    ([a-z_]+):\s*(.*)$') -or $null -eq $current) {
            throw "catalog.yaml linea ${number}: formato no admitido."
        }
        $key = $Matches[1]
        $raw = $Matches[2].Trim()
        if ($current.ContainsKey($key)) { throw "catalog.yaml linea ${number}: clave repetida '$key'." }
        if ($raw.StartsWith('[')) {
            if (-not $raw.EndsWith(']')) { throw "catalog.yaml linea ${number}: lista sin cerrar." }
            $current[$key] = @($raw.Substring(1, $raw.Length - 2).Split(',') | ForEach-Object { ConvertFrom-Scalar $_ } | Where-Object { $_ })
        }
        elseif (-not $raw) { throw "catalog.yaml linea ${number}: valor vacio o lista en bloque." }
        else { $current[$key] = ConvertFrom-Scalar $raw }
    }
    return , $docs
}

function Get-Folded([string]$Text) {
    if (-not $Text) { return '' }
    $formD = $Text.Normalize([System.Text.NormalizationForm]::FormD)
    return ([regex]::Replace($formD, '\p{Mn}', '')).ToLowerInvariant()
}

function Test-SafeRelative([string]$Path) {
    if (-not $Path) { return $false }
    if ($Path -match '^[A-Za-z]:' -or $Path.StartsWith('/') -or $Path.StartsWith('\')) { return $false }
    return -not (($Path -split '[\\/]') -contains '..')
}

function Test-Ignored([string]$Relative) {
    if (-not (Test-Path -LiteralPath (Join-Path $Root '.git'))) { return $false }
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try { & git -C $Root check-ignore -q -- $Relative 2>$null; return ($LASTEXITCODE -eq 0) }
    catch { return $false }
    finally { $ErrorActionPreference = $previous }
}

function Test-RepoPath([string]$Relative) {
    return Test-Path -Path (Join-Path $Root $Relative.TrimEnd('/'))
}

function Invoke-Search {
    $needles = @($Terms | Where-Object { $_ } | ForEach-Object { Get-Folded $_ })
    if ($needles.Count -eq 0) { Write-Output 'Uso: knowledge search <terminos> [-Category x] [-Tag y]'; exit 2 }
    $results = foreach ($doc in (Read-Catalog)) {
        if ($Category -and $doc['category'] -ne $Category) { continue }
        if ($Tag -and (@($doc['tags']) -notcontains $Tag)) { continue }
        if (-not (Test-SafeRelative $doc['path'])) { continue }
        $full = Join-Path $Root $doc['path']
        $body = if (Test-Path -LiteralPath $full -PathType Leaf) { Read-Text $full } else { '' }
        $meta = Get-Folded (($doc['title'], $doc['summary'], ((@($doc['tags'])) -join ' '), $doc['path']) -join ' ')
        $folded = Get-Folded $body
        $score = 0
        $all = $true
        foreach ($n in $needles) {
            $inMeta = $meta.Contains($n)
            $hits = [regex]::Matches($folded, [regex]::Escape($n)).Count
            if (-not $inMeta -and $hits -eq 0) { $all = $false; break }
            if ($inMeta) { $score += 100 }
            $score += [Math]::Min($hits, 20)
        }
        if (-not $all) { continue }
        # La base curada pesa mas que un informe historico.
        if ($doc['status'] -ne 'HISTORICAL') { $score += 50 }
        if ($doc['path'].StartsWith('knowledge/')) { $score += 50 }
        $snippet = $body -split "`r?`n" | Where-Object {
            $l = Get-Folded $_
            @($needles | Where-Object { $l.Contains($_) }).Count -gt 0
        } | Select-Object -First 1
        [pscustomobject]@{ Score = $score; Doc = $doc; Snippet = $snippet }
    }
    $sorted = @($results | Sort-Object -Property Score -Descending)
    if ($sorted.Count -eq 0) { Write-Output 'Sin resultados.'; exit 0 }
    foreach ($r in ($sorted | Select-Object -First 12)) {
        Write-Output ("{0}  [{1}]" -f $r.Doc['path'], $r.Doc['status'])
        Write-Output ("    {0}" -f $r.Doc['title'])
        if ($r.Snippet) {
            $s = $r.Snippet.Trim()
            if ($s.Length -gt 140) { $s = $s.Substring(0, 140) + '...' }
            Write-Output ("    > {0}" -f $s)
        }
    }
    Write-Output ("{0} documento(s); se muestran hasta 12." -f $sorted.Count)
}

function Invoke-Index {
    $docs = Read-Catalog
    foreach ($group in ($docs | ForEach-Object { [pscustomobject]$_ } | Group-Object category | Sort-Object Name)) {
        if ($Category -and $group.Name -ne $Category) { continue }
        Write-Output ("== {0} ({1})" -f $group.Name, $group.Count)
        foreach ($d in ($group.Group | Sort-Object path)) {
            Write-Output ("  {0} - {1} [{2}]" -f $d.path, $d.title, $d.status)
        }
    }
}

function Invoke-Status {
    $items = (Read-Catalog) | ForEach-Object { [pscustomobject]$_ }
    Write-Output ("Documentos catalogados: {0}" -f @($items).Count)
    Write-Output 'Por estado:'
    $items | Group-Object status | Sort-Object Name | ForEach-Object { Write-Output ("  {0}: {1}" -f $_.Name, $_.Count) }
    Write-Output 'Por categoria:'
    $items | Group-Object category | Sort-Object Name | ForEach-Object { Write-Output ("  {0}: {1}" -f $_.Name, $_.Count) }
}

function Invoke-Validate {
    $errors = New-Object System.Collections.ArrayList
    $warnings = New-Object System.Collections.ArrayList
    if (-not (Test-Path -LiteralPath $IndexPath)) { [void]$errors.Add('Falta knowledge/INDEX.md') }
    $docs = Read-Catalog
    $ids = @{}
    $paths = @{}
    $titles = @{}

    foreach ($doc in $docs) {
        $id = $doc['id']
        foreach ($field in 'id', 'path', 'title', 'category', 'status') {
            if (-not $doc[$field]) { [void]$errors.Add("Entrada '$id': falta '$field'") }
        }
        if ($id) {
            if ($ids.ContainsKey($id)) { [void]$errors.Add("ID duplicado: $id") } else { $ids[$id] = $true }
        }
        if (-not $doc['summary']) { [void]$warnings.Add("${id}: sin resumen") }
        if ($doc['status'] -and ($States -cnotcontains $doc['status'])) { [void]$errors.Add("${id}: estado invalido '$($doc['status'])'") }

        $date = $doc['last_verified']
        if ($date) {
            $parsed = [datetime]::MinValue
            if (-not [datetime]::TryParseExact($date, 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$parsed)) {
                [void]$errors.Add("${id}: fecha invalida '$date'")
            }
            elseif ($parsed.Date -gt (Get-Date).Date) { [void]$errors.Add("${id}: fecha de verificacion futura '$date'") }
            elseif (((Get-Date) - $parsed).TotalDays -gt 180) { [void]$warnings.Add("${id}: sin revisar hace mas de 180 dias") }
        }
        if ($doc['status'] -eq 'VERIFIED') {
            if (-not $date) { [void]$errors.Add("${id}: VERIFIED sin last_verified") }
            if (@($doc['sources']).Count -eq 0 -or -not $doc['sources']) { [void]$errors.Add("${id}: VERIFIED sin sources") }
        }

        foreach ($ref in @($doc['path']) + @($doc['sources']) + @($doc['related_paths'])) {
            if (-not $ref) { continue }
            if (-not (Test-SafeRelative $ref)) { [void]$errors.Add("${id}: ruta insegura o absoluta '$ref'"); continue }
            if (-not (Test-RepoPath $ref)) {
                if ($doc['local_only'] -eq 'true' -or (Test-Ignored $ref)) { [void]$warnings.Add("${id}: archivo local ausente '$ref'") }
                else { [void]$errors.Add("${id}: ruta inexistente '$ref'") }
            }
        }

        $path = $doc['path']
        if ($path) {
            if ($paths.ContainsKey($path)) { [void]$errors.Add("Ruta catalogada dos veces: $path") } else { $paths[$path] = $doc }
            $full = Join-Path $Root $path
            if ((Test-SafeRelative $path) -and (Test-Path -LiteralPath $full -PathType Leaf) -and (Get-Item -LiteralPath $full).Length -lt 120) {
                [void]$warnings.Add("${id}: documento casi vacio")
            }
        }
        $t = Get-Folded $doc['title']
        if ($t) {
            if ($titles.ContainsKey($t)) { [void]$warnings.Add("Titulo repetido: '$($doc['title'])' ($($titles[$t]), $id)") } else { $titles[$t] = $id }
        }
    }

    # Enlaces Markdown: error en la base y en instrucciones; advertencia en documentos previos.
    $markdown = @{}
    foreach ($p in $paths.Keys) { if ($p -like '*.md') { $markdown[$p] = $true } }
    $knowledgeDir = Join-Path $Root 'knowledge'
    $knowledgeFiles = @(Get-ChildItem -LiteralPath $knowledgeDir -Recurse -File -Filter '*.md' |
            ForEach-Object { $_.FullName.Substring($Root.Length + 1).Replace('\', '/') })
    foreach ($p in $knowledgeFiles) { $markdown[$p] = $true }

    $linkCount = 0
    foreach ($relative in $markdown.Keys) {
        $full = Join-Path $Root $relative
        if (-not (Test-Path -LiteralPath $full)) { continue }
        $strict = $relative.StartsWith('knowledge/') -or $relative -eq 'AGENTS.md' -or $relative -eq 'CLAUDE.md'
        $text = [regex]::Replace((Read-Text $full), '(?s)```.*?```', '')
        foreach ($m in [regex]::Matches($text, '\]\(([^)\s]+)\)')) {
            $target = ($m.Groups[1].Value -split '#')[0]
            if (-not $target -or $target -match '^[a-z][a-z0-9+.-]+:') { continue }
            $linkCount++
            $resolved = [System.IO.Path]::GetFullPath((Join-Path (Split-Path -Parent $full) ([uri]::UnescapeDataString($target))))
            $message = "${relative}: enlace roto '$target'"
            if (-not $resolved.StartsWith($Root, [StringComparison]::OrdinalIgnoreCase)) { $message = "${relative}: enlace fuera del repositorio '$target'" }
            elseif (Test-Path -LiteralPath $resolved) { continue }
            if ($strict) { [void]$errors.Add($message) } else { [void]$warnings.Add($message) }
        }
        if ($relative.StartsWith('knowledge/') -and $text -match '(?<![A-Za-z])[A-Za-z]:\\') {
            [void]$warnings.Add("${relative}: contiene una ruta absoluta local")
        }
    }

    # Toda pagina de la base debe estar catalogada y ser alcanzable desde el indice.
    $indexText = if (Test-Path -LiteralPath $IndexPath) { Read-Text $IndexPath } else { '' }
    foreach ($p in $knowledgeFiles) {
        if (-not $paths.ContainsKey($p)) { [void]$errors.Add("Sin entrada en el catalogo: $p") }
        $inner = $p.Substring('knowledge/'.Length)
        if ($inner -ne 'INDEX.md' -and -not $indexText.Contains("($inner)")) { [void]$errors.Add("No enlazado desde INDEX.md: $p") }
    }
    # Documentacion del repositorio que nadie catalogo.
    $docsDir = Join-Path $Root 'docs'
    if (Test-Path -LiteralPath $docsDir) {
        foreach ($f in (Get-ChildItem -LiteralPath $docsDir -File -Filter '*.md')) {
            $p = 'docs/' + $f.Name
            if (-not $paths.ContainsKey($p)) { [void]$warnings.Add("Documento sin catalogar: $p") }
        }
    }

    foreach ($e in $errors) { Write-Output "ERROR: $e" }
    foreach ($w in $warnings) { Write-Output "AVISO: $w" }
    Write-Output ("Entradas: {0}; enlaces revisados: {1}; errores: {2}; advertencias: {3}" -f $docs.Count, $linkCount, $errors.Count, $warnings.Count)
    if ($errors.Count -gt 0) { exit 1 }
    exit 0
}

try {
    switch ($Command.ToLowerInvariant()) {
        'search' { Invoke-Search }
        'index' { Invoke-Index }
        'status' { Invoke-Status }
        'validate' { Invoke-Validate }
        default {
            Write-Output 'Uso: knowledge <search|index|status|validate> [terminos] [-Category x] [-Tag y]'
            if ($Command -ne 'help') { exit 2 }
        }
    }
}
catch {
    Write-Output "ERROR: $($_.Exception.Message)"
    exit 1
}
