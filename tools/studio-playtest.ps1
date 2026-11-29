# Launches Roblox Studio with the built place, presses Play, waits, and reports.
# Usage: powershell -ExecutionPolicy Bypass -File tools/studio-playtest.ps1
param(
	[string]$Place = "",
	[int]$BootSeconds = 40,
	[int]$PlaySeconds = 30,
	[string]$Shot = "$env:TEMP\opencode\studio-playtest.png"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
if (-not $Place) { $Place = Join-Path $root "game.rbxl" }

# 1. Build fresh from source.
& (Join-Path $root "tools\cli\rojo.exe") build (Join-Path $root "default.project.json") --output $Place
if ($LASTEXITCODE -ne 0) { throw "rojo build failed" }

# 2. Close only the Studio window showing this place.
Get-Process -Name "RobloxStudioBeta" -ErrorAction SilentlyContinue |
	Where-Object { $_.MainWindowTitle -like "*game.rbxl*" } |
	Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2

# 3. Launch Studio with the place.
$exe = Get-ChildItem "$env:LOCALAPPDATA\Roblox\Versions" -Directory |
	ForEach-Object { Join-Path $_.FullName "RobloxStudioBeta.exe" } |
	Where-Object { Test-Path $_ } |
	Select-Object -First 1
if (-not $exe) { throw "RobloxStudioBeta.exe not found" }
Start-Process -FilePath $exe -ArgumentList ('"' + $Place + '"') `
	-RedirectStandardOutput "$env:TEMP\opencode\studio-stdout.txt" `
	-RedirectStandardError "$env:TEMP\opencode\studio-stderr.txt"

# Studio can take a while to boot on a busy machine; poll instead of a fixed wait.
$studio = $null
$deadline = (Get-Date).AddSeconds([Math]::Max($BootSeconds, 120))
do {
	Start-Sleep -Seconds 2
	$studio = Get-Process -Name "RobloxStudioBeta" -ErrorAction SilentlyContinue |
		Where-Object { $_.MainWindowTitle -like "*game.rbxl*" } |
		Select-Object -First 1
} while (-not $studio -and (Get-Date) -lt $deadline)
if (-not $studio) { throw "Studio window did not open" }
Start-Sleep -Seconds 8

# 4. Click Play (DPI-aware so coordinates match the real screen).
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class StudioTestDpi { [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr v); }
public class StudioTestMouse {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, UIntPtr e);
}
"@
[StudioTestDpi]::SetProcessDpiAwarenessContext([IntPtr](-4)) | Out-Null
$ws = New-Object -ComObject WScript.Shell
$ws.AppActivate($studio.Id) | Out-Null
Start-Sleep -Seconds 2

function Click-At([int]$x, [int]$y) {
	[StudioTestMouse]::SetCursorPos($x, $y) | Out-Null
	Start-Sleep -Milliseconds 250
	[StudioTestMouse]::mouse_event(0x0002, 0, 0, 0, [UIntPtr]::Zero)
	Start-Sleep -Milliseconds 90
	[StudioTestMouse]::mouse_event(0x0004, 0, 0, 0, [UIntPtr]::Zero)
}

# First click focuses the window; the second actually presses Play.
Click-At 600 20
Start-Sleep -Milliseconds 600
Click-At 175 105
Start-Sleep -Seconds 3

# Close the Lemonade plugin popup if it opened over the viewport.
Click-At 1164 411

Start-Sleep -Seconds 8
$log = Get-ChildItem "$env:LOCALAPPDATA\Roblox\logs" -Filter "*.log" |
	Sort-Object LastWriteTime -Descending | Select-Object -First 1
$booted = Select-String -Path $log.FullName -Pattern "bootstrap complete" -Quiet
if (-not $booted) {
	Write-Output "Play did not start on first click; retrying"
	$ws.AppActivate($studio.Id) | Out-Null
	Start-Sleep -Seconds 1
	Click-At 600 20
	Start-Sleep -Milliseconds 600
	Click-At 175 105
}

Start-Sleep -Seconds $PlaySeconds

# 5. Screenshot and report. Re-focus Studio first so the capture shows the game.
$ws.AppActivate($studio.Id) | Out-Null
Start-Sleep -Seconds 2
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$b = [System.Windows.Forms.SystemInformation]::VirtualScreen
$bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($b.X, $b.Y, 0, 0, $bmp.Size)
New-Item -ItemType Directory -Force -Path (Split-Path $Shot) | Out-Null
$bmp.Save($Shot, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()
Write-Output "SCREENSHOT: $Shot"

$log = Get-ChildItem "$env:LOCALAPPDATA\Roblox\logs" -Filter "*.log" |
	Sort-Object LastWriteTime -Descending | Select-Object -First 1
Write-Output "LOG: $($log.Name)"
Select-String -Path $log.FullName -Pattern "TimeSanctuary|HUDDBG|attempt to|Stack Begin|CreatorError|bootstrap" |
	Select-Object -Last 40 | ForEach-Object { $_.Line }
