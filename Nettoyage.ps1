# Analyse et nettoyage des fichiers obsolètes de Windows (utilisé par NettoyageWidget.ps1).
#   -Mode Scan  : mesure chaque catégorie et écrit le résultat JSON dans -Out
#   -Mode Clean : supprime les catégories listées dans -Categories et écrit les octets libérés dans -Out
# Les catégories « admin » ne sont lisibles / supprimables qu'avec des droits administrateur.
param(
  [ValidateSet('Scan', 'Clean')][string]$Mode = 'Scan',
  [string]$Categories = '',
  [Parameter(Mandatory)][string]$Out,
  [string]$Root = ''   # test uniquement : remplace tous les dossiers par des sous-dossiers de $Root
)
$ErrorActionPreference = 'SilentlyContinue'
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value

function P($real) { if ($Root) { Join-Path $Root ($real -replace '[:\\]+', '_') } else { $real } }

# Id, libellé, admin requis, dossiers, âge minimal (heures) des fichiers supprimés, filtre de noms
$cats = @(
  @{ Id = 'recycle';  Admin = $false; Age = 0 }
  @{ Id = 'usertemp'; Admin = $false; Age = 24; Paths = @(P $env:TEMP) }
  @{ Id = 'wintemp';  Admin = $true;  Age = 24; Paths = @(P "$env:SystemRoot\Temp") }
  @{ Id = 'wu';       Admin = $true;  Age = 0;  Paths = @(P "$env:SystemRoot\SoftwareDistribution\Download") }
  @{ Id = 'do';       Admin = $true;  Age = 0;  Paths = @(P "$env:SystemRoot\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache") }
  @{ Id = 'logs';     Admin = $true;  Age = 168; Paths = @(
       (P "$env:ProgramData\Microsoft\Windows\WER\ReportArchive"), (P "$env:ProgramData\Microsoft\Windows\WER\ReportQueue"),
       (P "$env:ProgramData\Microsoft\Windows\WER\Temp"), (P "$env:SystemRoot\Minidump"), (P "$env:SystemRoot\Logs\CBS")) }
)

function Recycle-Paths {
  if ($Root) { return @(P 'RecycleBin') }
  Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | ForEach-Object { "$($_.DeviceID)\`$Recycle.Bin\$sid" } | Where-Object { Test-Path -LiteralPath $_ }
}

function Get-Files($cat) {
  $paths = if ($cat.Id -eq 'recycle') { @(Recycle-Paths) } else { $cat.Paths }
  $cutoff = (Get-Date).AddHours(-$cat.Age)
  foreach ($p in $paths) {
    $probe = $null
    [void](Get-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue -ErrorVariable probe)
    if ($probe | Where-Object { $_.CategoryInfo.Category -eq 'PermissionDenied' }) { $script:denied += @($probe); continue }
    if (-not (Test-Path -LiteralPath $p)) { continue }
    Get-ChildItem -LiteralPath $p -Recurse -Force -File -ErrorAction SilentlyContinue -ErrorVariable err |
      Where-Object { $_.Name -ne 'desktop.ini' -and $_.LastWriteTime -lt $cutoff }
    $script:denied += @($err)
  }
  # Fichier de vidage mémoire complet (catégorie journaux)
  if ($cat.Id -eq 'logs' -and -not $Root) { Get-Item -LiteralPath "$env:SystemRoot\MEMORY.DMP" -Force -ErrorAction SilentlyContinue }
}

function Remove-EmptyDirs($paths, [int]$ageHours = 0) {
  $cutoff = (Get-Date).AddHours(-$ageHours)
  foreach ($p in $paths) {
    if (-not (Test-Path -LiteralPath $p)) { continue }
    Get-ChildItem -LiteralPath $p -Recurse -Force -Directory -ErrorAction SilentlyContinue |
      Where-Object { $_.LastWriteTime -lt $cutoff } |
      Sort-Object { $_.FullName.Length } -Descending |
      ForEach-Object { if (-not (Get-ChildItem -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue | Select-Object -First 1)) { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue } }
  }
}

$result = [ordered]@{ admin = $isAdmin; time = (Get-Date).ToString('s'); cats = [ordered]@{} }

if ($Mode -eq 'Scan') {
  foreach ($c in $cats) {
    $script:denied = @()
    $m = @(Get-Files $c) | Measure-Object Length -Sum
    # Taille inconnue si le dossier n'est pas lisible sans droits administrateur
    $unknown = $c.Admin -and -not $isAdmin -and $script:denied.Count -gt 0 -and $m.Count -eq 0
    $result.cats[$c.Id] = [ordered]@{ bytes = [int64]($m.Sum); files = $m.Count; unknown = $unknown }
  }
}
else {
  $want = $Categories -split ',' | Where-Object { $_ }
  foreach ($c in $cats | Where-Object { $want -contains $_.Id }) {
    $freed = [int64]0; $count = 0; $failed = 0
    if ($c.Admin -and -not $isAdmin -and -not $Root) { $result.cats[$c.Id] = @{ freed = 0; files = 0; failed = 0; skipped = 'droits administrateur requis' }; continue }

    if ($c.Id -eq 'wu' -and -not $Root) { Stop-Service wuauserv, bits -Force -ErrorAction SilentlyContinue }
    if ($c.Id -eq 'do' -and -not $Root) {
      $before = (@(Get-Files $c) | Measure-Object Length -Sum).Sum
      Delete-DeliveryOptimizationCache -Force -ErrorAction SilentlyContinue
      $after = (@(Get-Files $c) | Measure-Object Length -Sum).Sum
      $result.cats[$c.Id] = @{ freed = [int64]($before - $after); files = 0; failed = 0 }
      continue
    }
    foreach ($f in @(Get-Files $c)) {
      $len = $f.Length
      try { Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop; $freed += $len; $count++ } catch { $failed++ }
    }
    if ($c.Id -eq 'recycle') {
      Remove-EmptyDirs @(Recycle-Paths)
      if (-not $Root) { Clear-RecycleBin -Force -ErrorAction SilentlyContinue }   # finit le travail (éléments de dossiers)
    } else { Remove-EmptyDirs $c.Paths $c.Age }
    if ($c.Id -eq 'wu' -and -not $Root) { Start-Service wuauserv -ErrorAction SilentlyContinue }
    $result.cats[$c.Id] = @{ freed = $freed; files = $count; failed = $failed }
  }
}

$result | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $Out -Encoding UTF8
