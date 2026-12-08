param([switch]$Loop, [switch]$Once, [switch]$Uninstall, [switch]$Pause, [string]$Wow = '', [string]$Region = '', [string]$Ruleset = '')

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Version = '1.0.0'
$Source = 'https://raw.githubusercontent.com/sanredz/LifeOnAzeroth-Addon/main/prices/LifeOnAzerothPrices.ps1'
$Base = 'https://github.com/sanredz/LifeOnAzeroth-Addon/releases/download/prices'
$Dir = Join-Path $env:LOCALAPPDATA 'LifeOnAzeroth'
$Self = Join-Path $Dir 'LifeOnAzerothPrices.ps1'
$Ini = Join-Path $Dir 'prices.ini'
$Log = Join-Path $Dir 'prices.log'
$Link = Join-Path ([Environment]::GetFolderPath('Startup')) 'Life on Azeroth prices.lnk'
$Remove = Join-Path ([Environment]::GetFolderPath('Programs')) 'Remove Life on Azeroth prices.lnk'
$Sets = @('PvP', 'Normal', 'Roleplay', 'Roleplay PvP')
$Regions = @('us', 'eu', 'kr', 'tw')

function Read-Settings {
  $s = @{}
  if (Test-Path $Ini) {
    foreach ($line in Get-Content $Ini) {
      $i = $line.IndexOf('=')
      if ($i -gt 0) { $s[$line.Substring(0, $i).Trim()] = $line.Substring($i + 1).Trim() }
    }
  }
  return $s
}

function Save-Settings($s) {
  New-Item -ItemType Directory -Force $Dir | Out-Null
  ($s.Keys | Sort-Object | ForEach-Object { "$_=$($s[$_])" }) | Set-Content -Path $Ini -Encoding UTF8
}

function Write-Log($text) {
  try {
    New-Item -ItemType Directory -Force $Dir | Out-Null
    if ((Test-Path $Log) -and (Get-Item $Log).Length -gt 200KB) { Remove-Item $Log }
    Add-Content -Path $Log -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm') + '  ' + $text)
  } catch {}
}

function Get-Forever($root) {
  if (-not $root) { return $null }
  $root = $root.TrimEnd('\', '/')
  if ((Split-Path $root -Leaf) -eq '_forever_' -and (Test-Path $root)) { return $root }
  $f = Join-Path $root '_forever_'
  if (Test-Path $f) { return $f }
  return $null
}

function Find-Wow {
  $roots = New-Object System.Collections.Generic.List[string]
  foreach ($key in 'HKLM:\SOFTWARE\WOW6432Node\Blizzard Entertainment\World of Warcraft', 'HKLM:\SOFTWARE\Blizzard Entertainment\World of Warcraft') {
    try {
      $p = (Get-ItemProperty -Path $key -ErrorAction Stop).InstallPath
      if ($p) { $d = Get-Item $p.TrimEnd('\') -ErrorAction Stop; while ($d) { $roots.Add($d.FullName); $d = $d.Parent } }
    } catch {}
  }
  foreach ($proc in @(Get-Process -Name 'Wow' -ErrorAction SilentlyContinue)) {
    try { if ($proc.Path) { $d = Get-Item (Split-Path $proc.Path) -ErrorAction Stop; while ($d) { $roots.Add($d.FullName); $d = $d.Parent } } } catch {}
  }
  foreach ($drive in [IO.DriveInfo]::GetDrives()) {
    if ($drive.DriveType -ne 'Fixed') { continue }
    foreach ($sub in '', 'Program Files (x86)', 'Program Files', 'Games', 'Battle.net', 'Blizzard') {
      $parent = Join-Path $drive.Name $sub
      foreach ($d in @(Get-ChildItem -Path $parent -Directory -Filter 'World of Warcraft*' -ErrorAction SilentlyContinue)) { $roots.Add($d.FullName) }
    }
  }
  foreach ($r in $roots) { if (Get-Forever $r) { return $r } }
  return $null
}

function Get-PortalRegion($forever) {
  $cfg = Join-Path $forever 'WTF\Config.wtf'
  if (Test-Path $cfg) {
    foreach ($line in Get-Content $cfg) {
      if ($line -match '^\s*SET portal "?([a-zA-Z]+)"?') { $v = $Matches[1].ToLower(); if ($Regions -contains $v) { return $v } }
    }
  }
  return 'us'
}

function Get-Rulesets($forever) {
  $found = @{}
  $acc = Join-Path $forever 'WTF\Account'
  if (Test-Path $acc) {
    foreach ($f in Get-ChildItem -Path $acc -Filter 'LifeOnAzeroth_Market.lua' -Recurse -ErrorAction SilentlyContinue) {
      $text = Get-Content $f.FullName -Raw
      $m = [regex]::Match($text, '\["houses"\]\s*=\s*\{([^}]*)\}')
      if ($m.Success) { foreach ($n in [regex]::Matches($m.Groups[1].Value, '\["([0-3])[AHB]"\]')) { $found[[int]$n.Groups[1].Value] = 1 } }
      $m = [regex]::Match($text, '\["rulesets"\]\s*=\s*\{([^}]*)\}')
      if ($m.Success) { foreach ($n in [regex]::Matches($m.Groups[1].Value, '\["([^"]+)"\]')) { $i = [array]::IndexOf($Sets, $n.Groups[1].Value); if ($i -ge 0) { $found[$i] = 1 } } }
    }
  }
  return @($found.Keys | Sort-Object)
}

function Test-WowRunning {
  return @(Get-Process -Name 'Wow' -ErrorAction SilentlyContinue).Count -gt 0
}

function Get-Text($url) {
  $wc = New-Object Net.WebClient
  $wc.Headers['User-Agent'] = "LifeOnAzerothPrices/$Version"
  $wc.Encoding = [Text.Encoding]::UTF8
  try { return $wc.DownloadString($url) } finally { $wc.Dispose() }
}

function Get-File($url, $path) {
  $wc = New-Object Net.WebClient
  $wc.Headers['User-Agent'] = "LifeOnAzerothPrices/$Version"
  try { $wc.DownloadFile($url, $path) } finally { $wc.Dispose() }
}

function Update-Prices($s, [switch]$Force) {
  $forever = Get-Forever $s['wow']
  if (-not $forever) { throw "Can't find World of Warcraft: Forever. Run the setup again with -Wow 'C:\path\to\World of Warcraft'." }
  $region = $s['region']
  if (-not ($Regions -contains $region)) { $region = Get-PortalRegion $forever }
  $rs = $s['ruleset']
  if ($rs -notmatch '^[0-3]$') {
    $rss = Get-Rulesets $forever
    $rs = if ($rss.Count) { [string]$rss[0] } else { '0' }
  }
  $stamps = (Get-Text "$Base/latest.json") | ConvertFrom-Json
  $st = $stamps.$region
  if (-not $st) { return "No prices for $($region.ToUpper()) yet." }
  $dataDir = Join-Path $forever 'Interface\AddOns\LifeOnAzeroth_Data'
  $file = Join-Path $dataDir 'Data.lua'
  $have = "$region-$rs-$($st.built)"
  if (-not $Force -and $s['have'] -eq $have -and (Test-Path $file) -and (Get-Item $file).Length -gt 1000) { return 'Up to date' }
  New-Item -ItemType Directory -Force $dataDir | Out-Null
  New-Item -ItemType Directory -Force $Dir | Out-Null
  $gz = Join-Path $Dir 'Data.lua.gz'
  Get-File "$Base/Data-$region-$rs.lua.gz" $gz
  $tmp = "$file.tmp"
  $in = [IO.File]::OpenRead($gz)
  try {
    $z = New-Object IO.Compression.GZipStream($in, [IO.Compression.CompressionMode]::Decompress)
    $out = [IO.File]::Create($tmp)
    try { $z.CopyTo($out) } finally { $out.Dispose(); $z.Dispose() }
  } finally { $in.Dispose() }
  Remove-Item $gz -ErrorAction SilentlyContinue
  $head = New-Object char[] 12
  $r = New-Object IO.StreamReader($tmp)
  try { [void]$r.Read($head, 0, 12) } finally { $r.Dispose() }
  if ((New-Object string (,$head)) -ne 'LOA_DATA = {') { Remove-Item $tmp; throw 'The downloaded price file looks broken. Trying again later.' }
  Move-Item -LiteralPath $tmp -Destination $file -Force
  $iface = '## Interface: 11509'
  $mtoc = Join-Path $forever 'Interface\AddOns\LifeOnAzeroth_Market\LifeOnAzeroth_Market.toc'
  if (Test-Path $mtoc) { $l = Get-Content $mtoc | Where-Object { $_ -like '## Interface:*' } | Select-Object -First 1; if ($l) { $iface = $l.Trim() } }
  $toc = "$iface`n## Title: Life on Azeroth: |cffffe08aData|r`n## Notes: Auction house prices for the Life on Azeroth Market, kept up to date by the Life on Azeroth price updater.`n## Author: sanredz`n## Version: $($st.v)`n`nData.lua`n"
  $tocPath = Join-Path $dataDir 'LifeOnAzeroth_Data.toc'
  if (-not (Test-Path $tocPath) -or ([IO.File]::ReadAllText($tocPath) -ne $toc)) { [IO.File]::WriteAllText($tocPath, $toc, (New-Object Text.UTF8Encoding $false)) }
  $s['have'] = $have
  Save-Settings $s
  $when = ([DateTimeOffset]::FromUnixTimeSeconds([long]$st.latest)).LocalDateTime.ToString('ddd HH:mm')
  return "New prices: $($region.ToUpper()) $($Sets[[int]$rs]), from $when. Type /reload in game."
}

function Start-Loop {
  $mutex = New-Object Threading.Mutex($false, 'LifeOnAzerothPrices')
  if (-not $mutex.WaitOne(0)) { return }
  $next = [DateTime]::MinValue
  $was = $false
  while ($true) {
    if (-not (Test-Path $Self)) { break }
    $wow = Test-WowRunning
    if ($wow -and -not $was) { $next = [DateTime]::MinValue }
    $was = $wow
    if ([DateTime]::Now -ge $next) {
      $s = Read-Settings
      $forever = Get-Forever $s['wow']
      $missing = -not $forever -or -not (Test-Path (Join-Path $forever 'Interface\AddOns\LifeOnAzeroth_Data\Data.lua'))
      if ($wow -or $missing) {
        try { Write-Log (Update-Prices $s); $next = [DateTime]::Now.AddMinutes((Get-Random -Minimum 20 -Maximum 31)) }
        catch { Write-Log ("Error: " + $_.Exception.Message); $next = [DateTime]::Now.AddMinutes((Get-Random -Minimum 10 -Maximum 21)) }
      } else { $next = [DateTime]::Now.AddMinutes(1) }
    }
    Start-Sleep -Seconds 30
  }
}

function Stop-Loops {
  $me = $PID
  Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.ProcessId -ne $me -and $_.CommandLine -like '*LifeOnAzerothPrices.ps1*-Loop*' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}

function Start-Hidden {
  $cmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Self`" -Loop"
  Start-Process -FilePath (Join-Path $env:WINDIR 'System32\conhost.exe') -ArgumentList $cmd -WindowStyle Hidden
}

function Install {
  Write-Host ''
  Write-Host 'Life on Azeroth price updater' -ForegroundColor Yellow
  Write-Host 'Keeps the Life on Azeroth Market addon''s prices fresh, with no app to install.'
  Write-Host ''
  $s = Read-Settings
  $root = if ($Wow) { $Wow } elseif (Get-Forever $s['wow']) { $s['wow'] } else { Find-Wow }
  if (-not (Get-Forever $root)) {
    Write-Host "Can't find World of Warcraft: Forever." -ForegroundColor Red
    Write-Host 'Run this again with your game folder, for example:'
    Write-Host '  & ([scriptblock]::Create((irm https://raw.githubusercontent.com/sanredz/LifeOnAzeroth-Addon/main/prices/LifeOnAzerothPrices.ps1))) -Wow "D:\Games\World of Warcraft"'
    return
  }
  $s['wow'] = $root
  if ($Region) { $s['region'] = $Region.ToLower() }
  if ($Ruleset) { $i = [array]::IndexOf($Sets, $Ruleset); if ($i -lt 0 -and $Ruleset -match '^[0-3]$') { $i = [int]$Ruleset }; if ($i -ge 0) { $s['ruleset'] = [string]$i } }
  $forever = Get-Forever $root
  Write-Host "Game folder: $forever"
  if (@(Get-Process -Name 'LifeOnAzerothCompanion' -ErrorAction SilentlyContinue).Count) {
    Write-Host 'The Life on Azeroth Companion app is running too. Quit it from its tray icon and turn off its Start with Windows, so only one of them writes prices.' -ForegroundColor Yellow
  }
  if (-not (Test-Path (Join-Path $forever 'Interface\AddOns\LifeOnAzeroth_Market'))) {
    Write-Host 'The Market addon is not installed yet. Get it from CurseForge (Life on Azeroth: Market), then this keeps its prices up to date.' -ForegroundColor Yellow
  }
  New-Item -ItemType Directory -Force $Dir | Out-Null
  if ($PSCommandPath -and (Test-Path $PSCommandPath)) { if ($PSCommandPath -ne $Self) { Copy-Item $PSCommandPath $Self -Force } }
  else { [IO.File]::WriteAllText($Self, (Get-Text $Source), (New-Object Text.UTF8Encoding $false)) }
  Save-Settings $s
  Stop-Loops
  $sh = New-Object -ComObject WScript.Shell
  $lnk = $sh.CreateShortcut($Link)
  $lnk.TargetPath = Join-Path $env:WINDIR 'System32\conhost.exe'
  $lnk.Arguments = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Self`" -Loop"
  $lnk.WorkingDirectory = $Dir
  $lnk.WindowStyle = 7
  $lnk.Description = 'Life on Azeroth price updater'
  $lnk.Save()
  $rm = $sh.CreateShortcut($Remove)
  $rm.TargetPath = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
  $rm.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$Self`" -Uninstall -Pause"
  $rm.WorkingDirectory = $Dir
  $rm.Description = 'Stops and removes the Life on Azeroth price updater'
  $rm.Save()
  Write-Host 'Downloading prices...'
  try { $msg = Update-Prices $s -Force; Write-Host $msg -ForegroundColor Green; Write-Log $msg }
  catch { Write-Host ('Could not download prices right now: ' + $_.Exception.Message) -ForegroundColor Red; Write-Host 'It tries again by itself in a few minutes.' }
  Start-Hidden
  Write-Host ''
  Write-Host 'Done. It runs quietly in the background and starts with Windows.' -ForegroundColor Green
  Write-Host 'It checks for new prices every 20-30 minutes while WoW is running.'
  Write-Host "Region and ruleset are read from your game. Settings: $Ini"
  Write-Host 'To stop and remove it, search the Start menu for "Remove Life on Azeroth prices".'
}

function Uninstall-Updater {
  Remove-Item $Link -ErrorAction SilentlyContinue
  Remove-Item $Remove -ErrorAction SilentlyContinue
  Remove-Item $Self -ErrorAction SilentlyContinue
  Stop-Loops
  Remove-Item $Ini, $Log -ErrorAction SilentlyContinue
  Write-Host 'Removed the Life on Azeroth price updater. The prices you have stay in the game.' -ForegroundColor Green
  if ($Pause) { Write-Host 'You can close this window.'; [void][Console]::ReadKey($true) }
}

if ($Uninstall) { Uninstall-Updater }
elseif ($Loop) { Start-Loop }
elseif ($Once) { Write-Host (Update-Prices (Read-Settings) -Force) }
else { Install }
