# organizar_mesa_deep.ps1 — v2.3.3 Standalone (PS5-safe | PRO + TIME-AWARE + MDN + Catalogo)
# Uso:
#   Preflight: powershell -NoProfile -ExecutionPolicy Bypass -File .\organizar_mesa_deep.ps1 -Preflight
#   Preview:   powershell -NoProfile -ExecutionPolicy Bypass -File .\organizar_mesa_deep.ps1 -DryRun -DateMode Earliest -PhotoSmart
#   Aplicar:   powershell -NoProfile -ExecutionPolicy Bypass -File .\organizar_mesa_deep.ps1 -DateMode Earliest -PhotoSmart

param(
    [switch]$Preflight,
    [switch]$DryRun,
    [ValidateSet('LastWrite','Creation','Earliest')]
    [string]$DateMode = 'Earliest',
    [switch]$PhotoSmart,
    [int]$Retries = 3,
    [int]$SleepMsBetweenRetries = 400
)

$ErrorActionPreference = 'Stop'

# ===== BASE =====

# Ajusta $ROOT para a pasta principal (um nível acima de assets)
if ($PSScriptRoot) {
    $ROOT = Split-Path $PSScriptRoot -Parent
} else {
    $ROOT = (Get-Location).Path
    if ($ROOT -like '*\assets') { $ROOT = Split-Path $ROOT -Parent }
}
$INBOX = Join-Path $ROOT '00_Inbox'
if (!(Test-Path -LiteralPath $INBOX)) {
    Write-Host "Pasta INBOX não encontrada. Criando: $INBOX"
    New-Item -ItemType Directory -Path $INBOX | Out-Null
}

# ===== INFO DE MODO E BANNER SIMPLES =====
$modeLabel = if ($Preflight) { 'PREFLIGHT (verificacao rapida)' } elseif ($DryRun) { 'PREVIEW (nao move nada)' } else { 'APLICAR (mover e renomear arquivos)' }
Write-Host "================== M.E.S.A. - ORGANIZADOR =================="
Write-Host ("Modo: {0}" -f $modeLabel)
Write-Host ("Pasta base: {0}" -f $ROOT)
Write-Host ("Inbox: {0}" -f $INBOX)
Write-Host "============================================================="

# ===== CONFIG EMBUTIDO (JSON valido, sem comentarios) =====
$CFG_JSON = @'
'@
$CFG = $CFG_JSON | ConvertFrom-Json
# ===== CONFIGURAÇÃO EXTERNA =====
$configPath = Join-Path $ROOT 'config.json'
if (!(Test-Path -LiteralPath $configPath)) {
    throw "Arquivo de configuração não encontrado: $configPath. Crie ou copie um config.json."
}
$CFG_JSON = Get-Content -Raw -Path $configPath
$CFG = $CFG_JSON | ConvertFrom-Json

# ===== UTILS =====
function Ensure-Dir { param([string]$Path) if (!(Test-Path -LiteralPath $Path)) { New-Item -ItemType Directory -Path $Path | Out-Null } }

function Remove-Diacritics {
    param([string]$s)
    if (-not $s) { return '' }
    $norm = $s.Normalize([Text.NormalizationForm]::FormD)
    -join ($norm.ToCharArray() | Where-Object {
        [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne [Globalization.UnicodeCategory]::NonSpacingMark
    })
}

function Slug {
    param([string]$s)
    if (-not $s) { return '' }
    $s = Remove-Diacritics $s
    $s = $s -replace '\s+', '_'      # espacos -> _
    $s = $s -replace '[^\w\-]+', '_' # nao-alfanum -> _
    $s = $s -replace '_+', '_'       # colapsa multiplos _
    $s.Trim('_')
}

function To-LongPath { param([string]$p) if ($p -like '\\?\*') { return $p } else { return "\\?\$p" } }

function Get-FileSmartDate {
    param([System.IO.FileInfo]$fi,[string]$Mode,[bool]$PhotoSmart)
    $lw = $fi.LastWriteTime
    $cr = $fi.CreationTime
    $dt = switch ($Mode) { 'LastWrite' { $lw } 'Creation' { $cr } default { if ($cr -lt $lw) { $cr } else { $lw } } }
    if ($PhotoSmart -and ($fi.Extension -match '^\.(jpg|jpeg)$')) {
        try {
            Add-Type -AssemblyName System.Drawing -ErrorAction SilentlyContinue
            $img = [System.Drawing.Image]::FromFile($fi.FullName)
            try {
                $prop = $img.GetPropertyItem(36867) # DateTaken
                $str = [System.Text.Encoding]::ASCII.GetString($prop.Value).Trim([char]0)
                if ($str -match '^\d{4}:\d{2}:\d{2} \d{2}:\d{2}:\d{2}$') {
                    $str2 = $str -replace ':','-',1 -replace ':','-',1
                    $ex = [datetime]::ParseExact($str2,'yyyy-MM-dd HH:mm:ss',$null)
                    if ($ex -lt $dt) { $dt = $ex }
                }
            } finally { $img.Dispose() }
        } catch { }
    }
    return $dt
}

function Build-Name {
    param([datetime]$dt,[string]$area,[string]$projeto,[string]$assunto,[string]$ext,[string]$destDir)
    $date     = (Get-Date $dt).ToString('yyyy-MM-dd')
    $areaS    = Slug $area
    $projS    = Slug $projeto
    $assuntoS = Slug $assunto
    for ($i = 1; $i -le 999; $i++) {
        $v     = ('v{0:D3}' -f $i)
        $name  = '{0}__{1}__{2}__{3}__{4}{5}' -f $date,$areaS,$projS,$assuntoS,$v,$ext
        $full  = Join-Path $destDir $name
        if (!(Test-Path -LiteralPath $full)) { return $full }
    }
    throw "Muitas versoes existentes para [$assuntoS] em [$destDir]"
}

function Safe-Move { param([string]$src,[string]$dst,[int]$Retries,[int]$SleepMs)
    for ($i=1; $i -le $Retries; $i++) {
        try {
            $srcP = if ($src.Length -ge 240) { To-LongPath $src } else { $src }
            $dstP = if ($dst.Length -ge 240) { To-LongPath $dst } else { $dst }
            Move-Item -LiteralPath $srcP -Destination $dstP -Force
            return $true
        } catch { if ($i -eq $Retries) { throw }; Start-Sleep -Milliseconds $SleepMs }
    }
}

# Substituir CsvEsc, Append-Log e Append-Catalog (usa AppendAllText com UTF8 sem BOM)
function CsvEsc { param($s) if ($null -eq $s) { '""' } else { '"' + ("$s".Replace('"','""')) + '"' } }

function Append-Log {
    param([string]$csv,[hashtable]$row)
    $line = ('{0},{1},{2},{3},{4},{5},{6},{7}' -f
        (CsvEsc $row.Action),
        (CsvEsc $row.Source),
        (CsvEsc $row.Dest),
        (CsvEsc $row.Area),
        (CsvEsc $row.Projeto),
        (CsvEsc $row.Assunto),
        (CsvEsc $row.Rule),
        (CsvEsc $row.Status)
    ) + [Environment]::NewLine
    $enc = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::AppendAllText($csv, $line, $enc)
}

function Append-Catalog {
  param([string]$catalogPath,[string]$mdn,[string]$src,[string]$dst,[string]$area,[string]$projeto,[string]$assunto,[datetime]$dateUsed,[string]$rule,[string]$status)
  $obj = [ordered]@{
    ts=(Get-Date).ToString('s'); mdn=$mdn; area=$area; projeto=$projeto; assunto=$assunto;
    src=$src; dst=$dst; date_used=$dateUsed.ToString('s'); rule=$rule; status=$status
  }
  $line = (($obj | ConvertTo-Json -Compress) + [Environment]::NewLine)
  $enc = New-Object System.Text.UTF8Encoding($false)
  [System.IO.File]::AppendAllText($catalogPath, $line, $enc)
}

function Make-MDN { param([string]$area,[int]$projCode,[int]$secCode,[int]$contentCode)
  $groups = $CFG.areas
  $g = $groups.$area; if (-not $g) { $g = 9 }
  if (-not $projCode) { $projCode = 0 }
  if (-not $secCode)  { $secCode  = 0 }
  if (-not $contentCode) { $contentCode = 99 }
  "{0}.{1:D3}.{2:D2}.{3:D2}" -f [int]$g, [int]$projCode, [int]$secCode, [int]$contentCode
}

function Map-ProjectCode { param([string]$projectKey) if (-not $projectKey) { return $null } $p = $CFG.projects.$projectKey; if ($p) { [int]$p.code } else { $null } }
function Map-SectionCode { param([string]$sectionKey) if (-not $sectionKey) { return $null } $s = $CFG.sections.$sectionKey; if ($s) { [int]$s } else { $null } }
function Map-ContentCode { param([string]$contentKey) if (-not $contentKey) { return 99 } $c = $CFG.content.$contentKey; if ($c) { [int]$c } else { 99 } }

function Compute-Dest {
    param([System.IO.FileInfo]$fi,[string]$DateMode,[bool]$PhotoSmart)
    $script:LastRuleUsed = 'DEFAULT'
    $base = $fi.BaseName; $name = $fi.Name; $ext  = ($fi.Extension).ToLower()
    if ($name -in @('CHECKLIST_DIARIO_INBOX.md','desktop.ini','Thumbs.db')) { return $null }

    $dt   = Get-FileSmartDate -fi $fi -Mode $DateMode -PhotoSmart:$PhotoSmart
    $yyyy = $dt.ToString('yyyy'); $MM   = $dt.ToString('MM')

    foreach ($r in $CFG.nameRules) {
        if ($name -match $r.pattern) {
            $area = $r.area; $projCode = Map-ProjectCode $r.project; $destRel  = $r.destSub
            $sectionCode = Map-SectionCode $r.section; $contentCode = Map-ContentCode $r.content
            $assunto = if ($r.assuntoFromBase) { Slug $base } else { if ($r.assunto) { $r.assunto } else { 'Item' } }
            $script:LastRuleUsed = "NAME:$($r.pattern)"
            return @{
                Area=$area; Projeto=$r.project; ProjetoCode=$projCode; Assunto=$assunto;
                DestDir=(Join-Path $ROOT $destRel); Date=$dt; Rule=$script:LastRuleUsed;
                SectionCode=$sectionCode; ContentCode=$contentCode
            }
        }
    }

    if ($CFG.extMap.PSObject.Properties.Name -contains $ext) {
        $m = $CFG.extMap.$ext
        $area = $m.area; $projCode = Map-ProjectCode $m.project
        $sectionCode = Map-SectionCode $m.section; $contentCode = Map-ContentCode $m.content
        $destRel = ($m.dest -replace '\{yyyy\}',$yyyy -replace '\{MM\}',$MM)
        $assunto = Slug $base; $script:LastRuleUsed = "EXT:$ext"
        return @{
            Area=$area; Projeto=$m.project; ProjetoCode=$projCode; Assunto=$assunto;
            DestDir=(Join-Path $ROOT $destRel); Date=$dt; Rule=$script:LastRuleUsed;
            SectionCode=$sectionCode; ContentCode=$contentCode
        }
    }

    $destRel = ($CFG.defaultTemplate -replace '\{yyyy\}',$yyyy -replace '\{MM\}',$MM)
    return @{
        Area='Arquivo'; Projeto=$null; ProjetoCode=$null; Assunto=(Slug $base);
        DestDir=(Join-Path $ROOT $destRel); Date=$dt; Rule='DEFAULT';
        SectionCode=$null; ContentCode=99
    }
}

### Pastas base genéricas para uso universal
$baseDirs = @(
    '00_Inbox',
    '10_Projetos\201_Projeto_Exemplo\01_Planejamento',
    '10_Projetos\201_Projeto_Exemplo\02_Execucao',
    '10_Projetos\201_Projeto_Exemplo\03_Materiais',
    '10_Projetos\201_Projeto_Exemplo\90_Entrega',
    '10_Projetos\202_Estudante\01_Planejamento',
    '10_Projetos\202_Estudante\02_Execucao',
    '10_Projetos\202_Estudante\03_Materiais',
    '10_Projetos\202_Estudante\90_Entrega',
    '10_Projetos\203_Profissional\01_Planejamento',
    '10_Projetos\203_Profissional\02_Execucao',
    '10_Projetos\203_Profissional\03_Materiais',
    '10_Projetos\203_Profissional\90_Entrega',
    '30_Recursos\301_Biblioteca_Imagens',
    '30_Recursos\302_Fontes_Modelos',
    '30_Recursos\303_Scripts_Modelos',
    '30_Recursos\304_CAD_BIM',
    '30_Recursos\305_Videos_Assets',
    '30_Recursos\306_Pacotes_Compactados',
    '40_Clientes',
    '80_Compartilhado\logs'
)
foreach ($rel in $baseDirs) { Ensure-Dir (Join-Path $ROOT $rel) }

# ===== PREFLIGHT E LOG =====
$logDir = Join-Path $ROOT '80_Compartilhado\logs'
Ensure-Dir $logDir
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'

# sem operador ternário: usa variável auxiliar
$modeName = if ($DryRun) { 'PREVIEW' } else { 'APPLY' }
$csvPath = Join-Path $logDir ("organizar_{0}_{1}.csv" -f $modeName, $stamp)
# Substitui Out-File por WriteAllText com UTF8 sem BOM
$enc = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($csvPath, "Action,Source,Dest,Area,Projeto,Assunto,Rule,Status" + [Environment]::NewLine, $enc)

# Catálogo JSONL
$catalogPath = Join-Path $logDir 'catalogue.jsonl'
if (!(Test-Path -LiteralPath $catalogPath)) { New-Item -Path $catalogPath -ItemType File | Out-Null }

if ($Preflight) {
    $files = Get-ChildItem -LiteralPath $INBOX -File -Recurse -Force -ErrorAction SilentlyContinue
    $count = 0; $bytes = 0; $maxLen = 0; $longCount = 0; $extCount = @{}
    foreach ($f in $files) {
        $count++; $bytes += $f.Length
        $len = $f.FullName.Length; if ($len -gt $maxLen) { $maxLen = $len }
        if ($len -ge 240) { $longCount++ }
        $e = ($f.Extension).ToLower(); if (-not $extCount.ContainsKey($e)) { $extCount[$e] = 0 }; $extCount[$e]++
    }
    $top = $extCount.GetEnumerator() | Sort-Object -Property Value -Descending | Select-Object -First 10 | ForEach-Object { "$($_.Key)=$($_.Value)" } | Out-String
    $lp = (Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' -Name LongPathsEnabled -ErrorAction SilentlyContinue).LongPathsEnabled
    $txt = @("PREFLIGHT REPORT","Data: $(Get-Date)","Arquivos: $count","Tamanho total (bytes): $bytes","Maior comprimento de caminho: $maxLen","Qtde caminhos >=240 chars: $longCount","Windows LongPathsEnabled: $lp","Top extensoes: $top") -join "`r`n"
    $pfPath = Join-Path $logDir ("preflight_{0}.txt" -f $stamp)
    $txt | Out-File -FilePath $pfPath -Encoding UTF8 -Force
    Write-Host $txt
    Write-Host ""
    Write-Host ("Relatorio salvo em: {0}" -f $pfPath)
    Write-Host ("Dica: use o PREVIEW para ver como ficara sem mover nada.")
    return
}

# ===== PROCESSAMENTO =====
$filesEnum = Get-ChildItem -LiteralPath $INBOX -File -Recurse -Force -ErrorAction SilentlyContinue
$movedCount = 0; $errorCount = 0; $previewCount = 0
foreach ($fi in $filesEnum) {
    $info = Compute-Dest -fi $fi -DateMode $DateMode -PhotoSmart:$PhotoSmart
    if ($null -eq $info) { continue }

    $ext    = [System.IO.Path]::GetExtension($fi.Name)
    $projForName = if ($info.Projeto) { $info.Projeto } else { '' }
    $target = Build-Name -dt $info.Date -area $info.Area -projeto $projForName -assunto $info.Assunto -ext $ext -destDir $info.DestDir

    if ($DryRun) {
        $projForLog = if ($info.Projeto) { $info.Projeto } else { '' }
        Append-Log -csv $csvPath -row @{ Action='PREVIEW'; Source=$fi.FullName; Dest=$target; Area=$info.Area; Projeto=$projForLog; Assunto=$info.Assunto; Rule=$info.Rule; Status='OK' }
    $previewCount++
        continue
    }

    Ensure-Dir $info.DestDir
    try {
        [void](Safe-Move -src $fi.FullName -dst $target -Retries $Retries -SleepMs $SleepMsBetweenRetries)
    Write-Host ("OK {0} -> {1}" -f $fi.Name,$target)
        $projForLog = if ($info.Projeto) { $info.Projeto } else { '' }
        Append-Log -csv $csvPath -row @{ Action='MOVED'; Source=$fi.FullName; Dest=$target; Area=$info.Area; Projeto=$projForLog; Assunto=$info.Assunto; Rule=$info.Rule; Status='OK' }
    $movedCount++

        $mdn = Make-MDN -area $info.Area -projCode $info.ProjetoCode -secCode $info.SectionCode -contentCode $info.ContentCode
        Append-Catalog -catalogPath $catalogPath -mdn $mdn -src $fi.FullName -dst $target -area $info.Area -projeto $projForLog -assunto $info.Assunto -dateUsed $info.Date -rule $info.Rule -status 'OK'
    }
    catch {
    $msg = $_.Exception.Message
        Write-Host ("ERR {0} -> {1} : {2}" -f $fi.Name,$target,$msg)
        $projForLog = if ($info.Projeto) { $info.Projeto } else { '' }
        Append-Log -csv $csvPath -row @{ Action='ERROR'; Source=$fi.FullName; Dest=$target; Area=$info.Area; Projeto=$projForLog; Assunto=$info.Assunto; Rule=$info.Rule; Status=$msg }
    $errorCount++
        $mdn = Make-MDN -area $info.Area -projCode $info.ProjetoCode -secCode $info.SectionCode -contentCode $info.ContentCode
        Append-Catalog -catalogPath $catalogPath -mdn $mdn -src $fi.FullName -dst $target -area $info.Area -projeto $projForLog -assunto $info.Assunto -dateUsed $info.Date -rule $info.Rule -status $msg
    }
}

# ===== LIMPAR DIRETORIOS VAZIOS DO INBOX =====
if (-not $DryRun) {
    $dirs = Get-ChildItem -LiteralPath $INBOX -Directory -Recurse -Force -ErrorAction SilentlyContinue | Sort-Object FullName -Descending
    foreach ($d in $dirs) {
        $hasChildren = (Get-ChildItem -LiteralPath $d.FullName -Force -ErrorAction SilentlyContinue | Measure-Object).Count
        if ($hasChildren -eq 0) { Remove-Item -LiteralPath $d.FullName -Force -ErrorAction SilentlyContinue }
    }
}

Write-Host ""
if ($DryRun) {
    Write-Host ("PREVIEW concluido. Itens analisados: {0}" -f $previewCount)
} else {
    Write-Host ("APLICACAO concluida. Movidos: {0}  Erros: {1}" -f $movedCount,$errorCount)
}
Write-Host ("Relatorio CSV: {0}" -f $csvPath)
Write-Host ("Catalogo JSONL: {0}" -f $catalogPath)
Write-Host ("Dica: use 'Desfazer' pelo menu para reverter usando o ultimo CSV de APPLY.")
