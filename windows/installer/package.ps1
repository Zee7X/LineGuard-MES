# Packages the Flutter Windows release build into a portable zip and an Inno Setup installer.
# Usage (repo root, after `flutter build windows --release`):
#   pwsh windows/installer/package.ps1 -Variant windows -Version 0.2.2 [-ServerZip path\to\lineguard-api-windows-demo.zip]
param(
  [string]$Variant = 'windows',
  [string]$Version = '0.0.0',
  [string]$ServerZip = ''
)
$ErrorActionPreference = 'Stop'

$release = (Resolve-Path 'build/windows/x64/runner/Release').Path
if (-not (Test-Path "$release/lineguard_mes.exe")) { throw "lineguard_mes.exe not found in $release" }

# App-local Visual C++ runtime, so the app starts on PCs without the VC++ Redistributable installed.
foreach ($dll in 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') {
  Copy-Item (Join-Path $env:WINDIR "System32/$dll") $release -Force
}

New-Item -ItemType Directory -Force dist | Out-Null
$dist = (Resolve-Path dist).Path

# Portable zip (no install needed).
Compress-Archive -Path "$release/*" -DestinationPath "$dist/lineguard-mes-$Variant.zip" -Force

# Inno Setup compiler: preinstalled on some runner images, otherwise install it.
$iscc = @("${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe", "$env:ProgramFiles\Inno Setup 6\ISCC.exe") |
  Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) {
  choco install innosetup -y --no-progress | Out-Null
  $iscc = @("${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe", "$env:ProgramFiles\Inno Setup 6\ISCC.exe") |
    Where-Object { Test-Path $_ } | Select-Object -First 1
}
if (-not $iscc) { throw 'Inno Setup (ISCC.exe) not available' }

$defines = @("/DAppVersion=$Version", "/DVariant=$Variant", "/DSourceDir=$release")
if ($ServerZip) {
  $server = Join-Path $env:RUNNER_TEMP 'lineguard-server'
  if (Test-Path $server) { Remove-Item $server -Recurse -Force }
  Expand-Archive $ServerZip -DestinationPath $server
  if (-not (Test-Path "$server/run-demo.cmd")) { throw 'run-demo.cmd missing from server package' }
  $defines += "/DServerDir=$server"
}

& $iscc @defines "/O$dist" windows/installer/lineguard.iss
if ($LASTEXITCODE -ne 0) { throw "ISCC failed with exit code $LASTEXITCODE" }
Get-ChildItem $dist | Format-Table Name, Length
