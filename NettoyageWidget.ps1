# Widget de bureau : espace des disques + nettoyage de la corbeille et des fichiers obsolètes de Windows.
# Toujours au premier plan, déplaçable. Clic droit : analyser, premier plan, quitter.
param([string]$Snapshot)   # -Snapshot fichier.png : capture du widget après l'analyse puis fermeture (test)
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

$worker  = Join-Path $PSScriptRoot 'Nettoyage.ps1'
$cfgDir  = Join-Path $env:APPDATA 'NettoyageWidget'
$cfgFile = Join-Path $cfgDir 'settings.json'
$cfg = [pscustomobject]@{ left = -1; top = -1; topmost = $true; unchecked = @(); lastClean = ''; lastFreed = 0 }
if (Test-Path $cfgFile) { try { $s = Get-Content $cfgFile -Raw | ConvertFrom-Json; foreach ($p in $s.PSObject.Properties) { $cfg.$($p.Name) = $p.Value } } catch {} }
function Save-Cfg { try { if (-not (Test-Path $cfgDir)) { New-Item -ItemType Directory $cfgDir | Out-Null }; $cfg | ConvertTo-Json | Set-Content $cfgFile -Encoding UTF8 } catch {} }

$cats = @(
  @{ Id = 'recycle';  Label = 'Corbeille';                       Admin = $false; Tip = 'Tous les éléments de la corbeille, sur tous les disques.' }
  @{ Id = 'usertemp'; Label = 'Fichiers temporaires';            Admin = $false; Tip = 'Dossier TEMP de ton compte. Seuls les fichiers de plus de 24 h sont supprimés (ceux en cours d''utilisation sont ignorés).' }
  @{ Id = 'wintemp';  Label = 'Temporaires de Windows';          Admin = $true;  Tip = 'C:\Windows\Temp, fichiers de plus de 24 h.' }
  @{ Id = 'wu';       Label = 'Cache de Windows Update';         Admin = $true;  Tip = 'Mises à jour déjà téléchargées et installées. Windows les retélécharge si besoin.' }
  @{ Id = 'do';       Label = 'Cache d''optimisation de distribution'; Admin = $true; Tip = 'Morceaux de mises à jour partagés avec les autres PC. Vidé avec l''outil officiel de Windows.' }
  @{ Id = 'logs';     Label = 'Rapports d''erreurs et journaux';  Admin = $true;  Tip = 'Rapports de plantage, fichiers de vidage mémoire et journaux CBS de plus de 7 jours.' }
)

$rowsXaml = ($cats | ForEach-Object {
  $shield = if ($_.Admin) { '<TextBlock Text="&#xEA18;" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="11" Foreground="#7A6E70" Margin="6,0,0,0" VerticalAlignment="Center" ToolTip="Demande l''autorisation administrateur au moment du nettoyage"/>' } else { '' }
  @"
        <DockPanel Margin="0,3,0,0" ToolTip="$([Security.SecurityElement]::Escape($_.Tip))">
          <TextBlock Name="s_$($_.Id)" DockPanel.Dock="Right" Text="…" Foreground="#F3EDED" FontFamily="Segoe UI Semibold" FontSize="12" VerticalAlignment="Center"/>
          <StackPanel Orientation="Horizontal">
            <CheckBox Name="c_$($_.Id)" IsChecked="True" VerticalAlignment="Center" Margin="0,0,6,0"/>
            <TextBlock Text="$([Security.SecurityElement]::Escape($_.Label))" Foreground="#D9CFD0" FontFamily="Segoe UI" FontSize="12" VerticalAlignment="Center"/>
            $shield
          </StackPanel>
        </DockPanel>
"@ }) -join "`n"

[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        Title="Nettoyage" Width="326" SizeToContent="Height" WindowStyle="None" AllowsTransparency="True"
        Background="Transparent" ResizeMode="NoResize" ShowInTaskbar="False" Topmost="True">
  <Border CornerRadius="6" Background="#B80C0A0B" BorderBrush="#99E3242B" BorderThickness="1" Padding="14,10,14,12" Margin="8">
    <Border.Effect><DropShadowEffect BlurRadius="18" ShadowDepth="0" Opacity="0.55" Color="#E3242B"/></Border.Effect>
    <Border.ContextMenu>
      <ContextMenu>
        <MenuItem Name="mScan" Header="Analyser maintenant"/>
        <MenuItem Name="mTop" Header="Toujours au premier plan" IsCheckable="True"/>
        <Separator/>
        <MenuItem Name="mMin" Header="Réduire"/>
        <MenuItem Name="mQuit" Header="Quitter"/>
      </ContextMenu>
    </Border.ContextMenu>
    <StackPanel>
      <DockPanel>
        <TextBlock Text="&#xE74D;" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="14" Foreground="#E3242B" VerticalAlignment="Center" Margin="0,0,8,0"/>
        <TextBlock Text="NETTOYAGE" Foreground="#E3242B" FontFamily="Bahnschrift" FontStretch="SemiCondensed" FontWeight="SemiBold" FontSize="14" VerticalAlignment="Center"><TextBlock.Effect><DropShadowEffect BlurRadius="10" ShadowDepth="0" Opacity="0.9" Color="#E3242B"/></TextBlock.Effect></TextBlock>
        <TextBlock Name="bMin" DockPanel.Dock="Right" Text="&#xE921;" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="11" Foreground="#9A8E90" Background="Transparent"
                   Cursor="Hand" ToolTip="Réduire" Padding="6,3,0,3" VerticalAlignment="Center"/>
        <Button Name="bScan" DockPanel.Dock="Right" HorizontalAlignment="Right" Background="Transparent" BorderThickness="0" Cursor="Hand"
                ToolTip="Analyser de nouveau" Padding="4,0">
          <TextBlock Text="&#xE72C;" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="12" Foreground="#9A8E90"/>
        </Button>
      </DockPanel>

      <ItemsControl Name="drives" Margin="0,8,0,2">
        <ItemsControl.ItemTemplate>
          <DataTemplate>
            <StackPanel Margin="0,0,0,6">
              <DockPanel>
                <TextBlock Text="{Binding Free}" DockPanel.Dock="Right" Foreground="#9A8E90" FontFamily="Segoe UI" FontSize="11"/>
                <TextBlock Text="{Binding Name}" Foreground="#D9CFD0" FontFamily="Segoe UI Semibold" FontSize="11" TextTrimming="CharacterEllipsis"/>
              </DockPanel>
              <Grid Height="4" Margin="0,3,0,0">
                <Border Background="#33E3242B" CornerRadius="2"/>
                <Border Background="{Binding Color}" CornerRadius="2" HorizontalAlignment="Left" Width="{Binding Bar}"/>
              </Grid>
            </StackPanel>
          </DataTemplate>
        </ItemsControl.ItemTemplate>
      </ItemsControl>

      <Border Height="1" Background="#33E3242B" Margin="0,2,0,6"/>
      <StackPanel>
$rowsXaml
      </StackPanel>
      <Border Height="1" Background="#33E3242B" Margin="0,8,0,6"/>
      <DockPanel>
        <TextBlock Name="tTotal" DockPanel.Dock="Right" Text="—" Foreground="#F3EDED" FontFamily="Bahnschrift" FontStretch="SemiCondensed" FontWeight="SemiBold" FontSize="17"/>
        <TextBlock Text="À LIBÉRER" Foreground="#FFB347" FontFamily="Bahnschrift" FontStretch="SemiCondensed" FontWeight="SemiBold" FontSize="10.5" VerticalAlignment="Center"/>
      </DockPanel>
      <Button Name="bClean" Margin="0,8,0,0" Height="30" Cursor="Hand" IsEnabled="False">
        <Button.Template>
          <ControlTemplate TargetType="Button">
            <Border Name="Bd" CornerRadius="4" Background="#1AE3242B" BorderBrush="#80E3242B" BorderThickness="1">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Bd" Property="Background" Value="#33E3242B"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="Bd" Property="Background" Value="#4DE3242B"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="Bd" Property="Opacity" Value="0.45"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Button.Template>
        <TextBlock Name="tClean" Text="Nettoyer" Foreground="#F5DADB" FontFamily="Segoe UI Semibold" FontSize="12"/>
      </Button>
      <TextBlock Name="tInfo" Text="Analyse en cours…" Foreground="#7A6E70" FontFamily="Segoe UI" FontSize="11" Margin="0,6,0,0" TextWrapping="Wrap"/>
    </StackPanel>
  </Border>
</Window>
"@
$win = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))

# Icône et identité propres : bouton à part dans la barre des tâches (pas sous PowerShell)
try {
  Add-Type -Namespace RexWidget -Name AppId -MemberDefinition '[DllImport("shell32.dll")] public static extern int SetCurrentProcessExplicitAppUserModelID([MarshalAs(UnmanagedType.LPWStr)] string id);'
  [void][RexWidget.AppId]::SetCurrentProcessExplicitAppUserModelID('RexWidgets.Nettoyage')
} catch {}
$iconPath = Join-Path $PSScriptRoot 'icon.ico'
if (Test-Path $iconPath) { try { $win.Icon = [Windows.Media.Imaging.BitmapFrame]::Create([Uri]$iconPath) } catch {} }
$n = @{}
'mScan','mTop','mQuit','bScan','drives','tTotal','bClean','tClean','tInfo' | ForEach-Object { $n[$_] = $win.FindName($_) }
foreach ($c in $cats) { $c.Check = $win.FindName("c_$($c.Id)"); $c.Size = $win.FindName("s_$($c.Id)") }

$fr = [Globalization.CultureInfo]::GetCultureInfo('fr-FR')
$script:bc = New-Object Windows.Media.BrushConverter
function Fmt-Size([double]$b) {
  if ($b -ge 1TB) { return ($b / 1TB).ToString('0.0', $fr) + ' To' }
  if ($b -ge 100GB) { return ($b / 1GB).ToString('0', $fr) + ' Go' }
  if ($b -ge 1GB) { return ($b / 1GB).ToString('0.0', $fr) + ' Go' }
  if ($b -ge 1MB) { return ($b / 1MB).ToString('0', $fr) + ' Mo' }
  if ($b -ge 1KB) { return ($b / 1KB).ToString('0', $fr) + ' Ko' }
  if ($b -gt 0) { return "$([int]$b) o" }
  return '0'
}

# ---------------- disques ----------------
function Update-Drives {
  $list = Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | Where-Object { $_.Size -gt 0 -and $_.VolumeName -ne 'Google Drive' } | ForEach-Object {
    $used = 1 - $_.FreeSpace / $_.Size
    $label = if ($_.VolumeName -and $_.VolumeName -ne 'Nouveau nom') { "$($_.DeviceID) $($_.VolumeName)" } else { $_.DeviceID }
    [pscustomobject]@{
      Name  = $label
      Free  = "$(Fmt-Size $_.FreeSpace) libres sur $(Fmt-Size $_.Size)"
      Bar   = [double][math]::Max(2, 280 * $used)
      Color = $script:bc.ConvertFromString($(if ($used -gt 0.9) { '#FF7A7F' } elseif ($used -gt 0.75) { '#FFB347' } else { '#E3242B' }))
    }
  }
  $n.drives.ItemsSource = @($list)
}

# ---------------- analyse / nettoyage (processus séparé, la fenêtre reste fluide) ----------------
$script:scan = $null; $script:job = $null; $script:jobOut = $null; $script:jobKind = $null

function Start-Worker([string]$mode, [string]$list, [bool]$elevated) {
  $script:jobOut = Join-Path $env:TEMP ("nettoyage-" + [guid]::NewGuid().ToString('N') + '.json')
  $argStr = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$worker`" -Mode $mode -Out `"$script:jobOut`""
  if ($list) { $argStr += " -Categories $list" }
  $p = @{ FilePath = 'powershell.exe'; ArgumentList = $argStr; PassThru = $true; WindowStyle = 'Hidden' }
  if ($elevated) { $p.Verb = 'RunAs' }
  try { $script:job = Start-Process @p; $script:jobKind = $mode; return $true }
  catch { $script:job = $null; return $false }   # autorisation administrateur refusée
}

function Read-Result {
  if (-not (Test-Path $script:jobOut)) { return $null }
  try { $r = Get-Content $script:jobOut -Raw -Encoding UTF8 | ConvertFrom-Json } catch { $r = $null }
  Remove-Item $script:jobOut -Force -ErrorAction SilentlyContinue
  return $r
}

function Start-Scan {
  if ($script:job) { return }
  Update-Drives
  $n.tInfo.Text = 'Analyse en cours…'
  $n.bClean.IsEnabled = $false
  [void](Start-Worker 'Scan' '' $false)
}

function Update-Total {
  if (-not $script:scan) { return }
  $total = [int64]0; $unknown = $false
  foreach ($c in $cats) {
    $v = $script:scan.cats.($c.Id)
    if ($c.Check.IsChecked) { if ($v.unknown) { $unknown = $true } else { $total += [int64]$v.bytes } }
  }
  $n.tTotal.Text = (Fmt-Size $total) + $(if ($unknown) { ' +' } else { '' })
  $n.bClean.IsEnabled = ($cats | Where-Object { $_.Check.IsChecked }).Count -gt 0
  $cfg.unchecked = @($cats | Where-Object { -not $_.Check.IsChecked } | ForEach-Object { $_.Id }); Save-Cfg
}

function Show-Scan($r) {
  $script:scan = $r
  foreach ($c in $cats) {
    $v = $r.cats.($c.Id)
    if ($v.unknown) { $c.Size.Text = '?'; $c.Size.ToolTip = 'Taille visible seulement avec les droits administrateur (demandés au nettoyage).' }
    else { $c.Size.Text = Fmt-Size $v.bytes; $c.Size.ToolTip = "$($v.files) fichier(s)" }
    $c.Size.Foreground = if ($v.unknown -or [int64]$v.bytes -eq 0) { '#7A6E70' } else { '#F3EDED' }
  }
  Update-Total
  $n.tInfo.Text = if ($cfg.lastClean) { "Dernier nettoyage : $($cfg.lastClean) · $(Fmt-Size $cfg.lastFreed) libérés" } else { 'Analysé à ' + (Get-Date -Format 'HH:mm') }
}

function Start-Clean {
  $sel = @($cats | Where-Object { $_.Check.IsChecked })
  if (-not $sel -or $script:job) { return }
  $lines = $sel | ForEach-Object {
    $v = $script:scan.cats.($_.Id)
    "  • $($_.Label) : $(if ($v.unknown) { 'taille inconnue' } else { Fmt-Size $v.bytes })"
  }
  $needAdmin = @($sel | Where-Object { $_.Admin }).Count -gt 0
  $msg = "Supprimer définitivement :`n`n$($lines -join "`n")`n`nCes fichiers ne pourront pas être récupérés." +
         $(if ($needAdmin) { "`n`nWindows va demander l'autorisation administrateur." } else { '' })
  if ([Windows.MessageBox]::Show($msg, 'Nettoyage', 'YesNo', 'Warning') -ne 'Yes') { return }
  $script:freeBefore = (Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | Measure-Object FreeSpace -Sum).Sum
  $n.bClean.IsEnabled = $false
  $n.tClean.Text = 'Nettoyage en cours…'
  $n.tInfo.Text = 'Suppression des fichiers…'
  if (-not (Start-Worker 'Clean' (($sel | ForEach-Object { $_.Id }) -join ',') $needAdmin)) {
    $n.tClean.Text = 'Nettoyer'; $n.bClean.IsEnabled = $true
    $n.tInfo.Text = 'Autorisation administrateur refusée : rien n''a été supprimé.'
  }
}

function Finish-Clean($r) {
  $n.tClean.Text = 'Nettoyer'
  if (-not $r) { $n.tInfo.Text = 'Le nettoyage n''a pas pu se terminer.'; Start-Scan; return }
  $freed = [int64]0; $failed = 0
  foreach ($p in $r.cats.PSObject.Properties) { $freed += [int64]$p.Value.freed; $failed += [int]$p.Value.failed }
  $cfg.lastClean = Get-Date -Format 'dd/MM HH:mm'; $cfg.lastFreed = $freed; Save-Cfg
  Start-Scan
  $script:afterClean = "Libéré : $(Fmt-Size $freed)" + $(if ($failed) { " · $failed fichier(s) en cours d'utilisation ignoré(s)" } else { '' })
}

# ---------------- fenêtre ----------------
$wa = [Windows.SystemParameters]::WorkArea
# Dernière position, sur n'importe quel écran (bureau virtuel complet), sinon position par défaut
$vl = [Windows.SystemParameters]::VirtualScreenLeft; $vt = [Windows.SystemParameters]::VirtualScreenTop
$vw = [Windows.SystemParameters]::VirtualScreenWidth; $vh = [Windows.SystemParameters]::VirtualScreenHeight
if (($cfg.left -ne -1 -or $cfg.top -ne -1) -and $cfg.left -gt $vl - 100 -and $cfg.left -lt $vl + $vw - 40 -and $cfg.top -gt $vt - 50 -and $cfg.top -lt $vt + $vh - 40) { $win.Left = $cfg.left; $win.Top = $cfg.top }
else { $win.Left = $wa.Right - 330; $win.Top = $wa.Top + 420 }
$win.Topmost = [bool]$cfg.topmost
$n.mTop.IsChecked = [bool]$cfg.topmost
foreach ($c in $cats) { if (@($cfg.unchecked) -contains $c.Id) { $c.Check.IsChecked = $false } }

$win.Add_MouseLeftButtonDown({ try { $win.DragMove() } catch {}; $cfg.left = $win.Left; $cfg.top = $win.Top; Save-Cfg })
foreach ($c in $cats) { $c.Check.Add_Click({ Update-Total }) }
$n.bScan.Add_Click({ Start-Scan })
$n.mScan.Add_Click({ Start-Scan })
$n.bClean.Add_Click({ Start-Clean })
$n.mTop.Add_Click({ $cfg.topmost = $n.mTop.IsChecked; $win.Topmost = $cfg.topmost; Save-Cfg })
$n.mQuit.Add_Click({ $win.Close() })
# Enregistre la position à la fermeture (quelle que soit la façon de fermer)
$win.Add_Closing({ if ($win.WindowState -eq 'Normal') { $cfg.left = $win.Left; $cfg.top = $win.Top } else { $cfg.left = $win.RestoreBounds.Left; $cfg.top = $win.RestoreBounds.Top }; Save-Cfg })

# Réduire : bouton dans la barre des tâches seulement pendant que le widget est réduit
function Minimize-Widget { $win.ShowInTaskbar = $true; $win.WindowState = 'Minimized' }
$win.Add_StateChanged({ $win.ShowInTaskbar = ($win.WindowState -eq 'Minimized') })
$win.FindName('bMin').Add_MouseLeftButtonDown({ param($s, $e) $e.Handled = $true; Minimize-Widget })
$win.FindName('mMin').Add_Click({ Minimize-Widget })

$script:afterClean = $null
$poll = New-Object Windows.Threading.DispatcherTimer
$poll.Interval = [TimeSpan]::FromMilliseconds(400)
$poll.Add_Tick({
  if (-not $script:job -or -not $script:job.HasExited) { return }
  $kind = $script:jobKind; $script:job = $null
  $r = Read-Result
  if ($kind -eq 'Scan') {
    if ($r) { Show-Scan $r } else { $n.tInfo.Text = 'Analyse impossible.' }
    if ($script:afterClean) { $n.tInfo.Text = $script:afterClean; $script:afterClean = $null }
    if ($Snapshot) { $script:snapDue = $true }
  } else { Finish-Clean $r }
})
# Nouvelle analyse toutes les 15 minutes
$rescan = New-Object Windows.Threading.DispatcherTimer
$rescan.Interval = [TimeSpan]::FromMinutes(15)
$rescan.Add_Tick({ Start-Scan })

$win.Add_ContentRendered({ $poll.Start(); $rescan.Start(); Start-Scan })

if ($Snapshot) {
  $snap = New-Object Windows.Threading.DispatcherTimer
  $snap.Interval = [TimeSpan]::FromMilliseconds(500)
  $snap.Add_Tick({
    if (-not $script:snapDue) { return }
    $snap.Stop()
    $el = $win.Content
    $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int]($el.ActualWidth * 2)), ([int]($el.ActualHeight * 2)), 192, 192, ([Windows.Media.PixelFormats]::Pbgra32)
    $bmp.Render($el)
    $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
    $fs = [IO.File]::Create($Snapshot); $enc.Save($fs); $fs.Close()
    $win.Close()
  })
  $snap.Start()
}

[void]$win.ShowDialog()
