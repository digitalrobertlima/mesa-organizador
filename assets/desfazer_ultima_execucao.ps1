param([switch]$Apply)

$ErrorActionPreference = 'Stop'

# Ajusta $ROOT para a pasta principal (um nível acima de assets)
if ($PSScriptRoot) {
  $ROOT = Split-Path $PSScriptRoot -Parent
} else {
  $ROOT = (Get-Location).Path
  if ($ROOT -like '*\assets') { $ROOT = Split-Path $ROOT -Parent }
}
$logDir = Join-Path $ROOT '80_Compartilhado\logs'

Write-Host "================== M.E.S.A. - DESFAZER ==================="
Write-Host ("Pasta base: {0}" -f $ROOT)
Write-Host ("Logs: {0}" -f $logDir)
Write-Host ("Modo: {0}" -f (if ($Apply) { 'APLICAR (desfazer de verdade)' } else { 'PREVIEW (nao move nada)' }))
Write-Host "============================================================"

function To-LongPath { param([string]$p) if ($p -like '\\?\*') { $p } else { "\\?\$p" } }
function Ensure-Dir { param([string]$Path) if (!(Test-Path -LiteralPath $Path)) { New-Item -ItemType Directory -Path $Path | Out-Null } }

$lastCsv = Get-ChildItem -LiteralPath $logDir -Filter 'organizar_APPLY_*.csv' |
  Sort-Object LastWriteTime -Descending | Select-Object -First 1

if (-not $lastCsv) { Write-Host "Nenhum registro de APLICACAO encontrado (organizar_APPLY_*.csv)."; Write-Host "Rode uma aplicacao antes ou verifique a pasta de logs."; exit 1 }

Write-Host ("Usando registro: {0}" -f $lastCsv.FullName)

$rows = Import-Csv -LiteralPath $lastCsv.FullName
$moves = $rows | Where-Object { $_.Action -eq 'MOVED' }

$previewOnly = -not $Apply
$ok = 0; $fail = 0; $seen = 0

foreach ($r in $moves) {
  $src = $r.Source
  $dst = $r.Dest

  if (!(Test-Path -LiteralPath $dst)) {
    Write-Host ("[SKIP] Arquivo destino nao existe mais: {0}" -f $dst)
    continue
  }

  $destDir = Split-Path -LiteralPath $src -Parent
  Ensure-Dir $destDir

  if ($previewOnly) {
    $seen++
    Write-Host ("DESFAZER PREVIEW: {0}  ->  {1}" -f $dst, $src)
    continue
  }

  try {
    $dstP = if ($dst.Length -ge 240) { To-LongPath $dst } else { $dst }
    $srcP = if ($src.Length -ge 240) { To-LongPath $src } else { $src }
    Move-Item -LiteralPath $dstP -Destination $srcP -Force
  $ok++
  } catch {
  $fail++
    Write-Host ("[ERR] {0} -> {1} : {2}" -f $dst,$src,$_.Exception.Message)
  }
}

if ($previewOnly) {
  Write-Host ("Preview do desfazer concluido. Movimentos possiveis: {0}" -f $seen)
  Write-Host "Para executar de verdade, rode novamente com -Apply."
} else {
  Write-Host ("Desfazer concluido. OK={0}  FAIL={1}" -f $ok,$fail)
}
