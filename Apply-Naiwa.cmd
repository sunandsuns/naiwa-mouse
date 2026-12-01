@echo off
setlocal
set "NAIWA_ONE_CLICK_DIR=%~dp0"
set "NAIWA_ONE_CLICK_MODE=%~1"
powershell.exe -NoProfile -NonInteractive -Command ^
  "$ErrorActionPreference = 'Stop';" ^
  "$root = Join-Path $env:LOCALAPPDATA 'NaiwaMotionCursors';" ^
  "$registryPath = 'Control Panel\Cursors';" ^
  "$scheme = 'Naiwa (Motion)';" ^
  "$roles = @('Arrow','Help','AppStarting','Wait','Crosshair','IBeam','NWPen','No','SizeNS','SizeWE','SizeNWSE','SizeNESW','SizeAll','UpArrow','Hand','Pin','Person');" ^
  "$chosen = @('Arrow', 'SizeWE', 'SizeNS', 'Hand', 'AppStarting', 'SizeAll', 'IBeam', 'No'); $animated = @('Arrow', 'SizeWE', 'SizeNS', 'Hand', 'AppStarting', 'SizeAll', 'IBeam', 'No');" ^
  "$slots = @('', 'Scheme Source') + $roles;" ^
  "function Get-Snapshot {" ^
  "  $existing = $key.GetValueNames(); foreach ($name in $slots) {" ^
  "    if ($name -in $existing) { [pscustomobject]@{ name=$name; present=$true; kind=$key.GetValueKind($name).ToString(); value=$key.GetValue($name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames) } }" ^
  "    else { [pscustomobject]@{ name=$name; present=$false } }" ^
  "  }" ^
  "};" ^
  "function Set-Snapshot($entries) {" ^
  "  if ($entries.Count -ne $slots.Count -or ($entries.name -join '|') -cne ($slots -join '|')) { throw 'The cursor backup is invalid.' };" ^
  "  foreach ($entry in $entries) {" ^
  "    if (-not $entry.present) { $key.DeleteValue([string]$entry.name, $false); continue };" ^
  "    $value = switch ($entry.kind) { 'DWord' { [int]$entry.value } 'QWord' { [long]$entry.value } 'Binary' { ,([byte[]]$entry.value) } 'MultiString' { ,([string[]]$entry.value) } default { [string]$entry.value } };" ^
  "    $key.SetValue([string]$entry.name, $value, [Microsoft.Win32.RegistryValueKind]$entry.kind);" ^
  "  }" ^
  "};" ^
  "function Update-Cursors { if (-not [Naiwa.NativeMouse]::SystemParametersInfoW(0x57, 0, [IntPtr]::Zero, 0)) { throw 'Windows could not reload the cursors.' } };" ^
  "try {" ^
  "  $extern = '[DllImport(' + [char]34 + 'user32.dll' + [char]34 + ', SetLastError=true)] public static extern bool SystemParametersInfoW(uint action, uint param, IntPtr value, uint flags);';" ^
  "  Add-Type -Namespace Naiwa -Name NativeMouse -MemberDefinition $extern;" ^
  "  New-Item -ItemType Directory -Path $root -Force | Out-Null;" ^
  "  $lock = [IO.File]::Open((Join-Path $root 'setup.lock'), 'OpenOrCreate', 'ReadWrite', 'None');" ^
  "  $backup = Join-Path $root 'previous-cursors.json';" ^
  "  $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($registryPath);" ^
  "  $before = @(Get-Snapshot);" ^
  "  if ($env:NAIWA_ONE_CLICK_MODE -eq 'restore') {" ^
  "    if (-not (Test-Path -LiteralPath $backup -PathType Leaf)) { Write-Host 'There is no saved cursor setup to restore.'; exit 0 };" ^
  "    $stored = Get-Content -LiteralPath $backup -Raw -Encoding UTF8 | ConvertFrom-Json;" ^
  "    try { Set-Snapshot $stored; Update-Cursors } catch { Set-Snapshot $before; Update-Cursors; throw };" ^
  "    Remove-Item -LiteralPath $backup; Write-Host 'Previous mouse cursors restored.';" ^
  "  } else {" ^
  "    $source = Join-Path $env:NAIWA_ONE_CLICK_DIR 'Cursors'; $target = Join-Path $root 'Cursors';" ^
  "    if ($target.Contains(',')) { throw 'This Windows profile path contains a comma. Use the cursor files in Mouse Properties instead.' };" ^
  "    $files = foreach ($role in $roles) { if ($role -notin $chosen) { ''; continue }; $extension = if ($role -in $animated) { '.ani' } else { '.cur' }; $role + $extension };" ^
  "    foreach ($file in ($files | Where-Object { $_ })) { if (-not (Test-Path -LiteralPath (Join-Path $source $file) -PathType Leaf)) { throw ('Extract the whole ZIP first. Missing: ' + $file) } };" ^
  "    New-Item -ItemType Directory -Path $target -Force | Out-Null;" ^
  "    foreach ($file in ($files | Where-Object { $_ })) { Copy-Item -LiteralPath (Join-Path $source $file) -Destination $target -Force };" ^
  "    $paths = @($files | ForEach-Object { if ($_) { Join-Path $target $_ } else { '' } });" ^
  "    if ($key.GetValue('') -ne $scheme -or -not (Test-Path -LiteralPath $backup -PathType Leaf)) {" ^
  "      $pending = $backup + '.tmp'; $before | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $pending -Encoding UTF8;" ^
  "      if ([IO.File]::Exists($backup)) { [IO.File]::Replace($pending, $backup, [NullString]::Value) } else { [IO.File]::Move($pending, $backup) };" ^
  "    };" ^
  "    $schemes = $key.CreateSubKey('Schemes');" ^
  "    try {" ^
  "      $schemes.SetValue($scheme, ($paths -join ','), [Microsoft.Win32.RegistryValueKind]::String);" ^
  "      for ($i = 0; $i -lt $roles.Count; $i++) { $key.SetValue($roles[$i], $paths[$i], [Microsoft.Win32.RegistryValueKind]::ExpandString) };" ^
  "      $key.SetValue('', $scheme, [Microsoft.Win32.RegistryValueKind]::String);" ^
  "      $key.SetValue('Scheme Source', 2, [Microsoft.Win32.RegistryValueKind]::DWord); Update-Cursors;" ^
  "    } catch { Set-Snapshot $before; Update-Cursors; throw };" ^
  "    Write-Host 'Naiwa motion mouse cursors applied.';" ^
  "  }" ^
  "} catch { Write-Host $_.Exception.Message; exit 1 } finally {" ^
  "  if ($schemes) { $schemes.Dispose() }; if ($key) { $key.Dispose() }; if ($lock) { $lock.Dispose() };" ^
  "}"
if errorlevel 1 (
  pause
  exit /b 1
)
