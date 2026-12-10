# Player-facing build for the release kit ("Build Chronicles of the Sword.bat").
#
# The kit holds no game code. This script gets the RetroPorting toolchain
# (once), asks for YOUR Chronicles of the Sword disc images (Disc 1, and Disc 2
# when it is not beside Disc 1), then runs scripts\setup.ps1, which recompiles
# the game from Disc 1 and builds it on this PC.
#
#   powershell -ExecutionPolicy Bypass -File scripts\install.ps1 [-Cue "C:\path\...(Disc 1).cue"] [-Cue2 "...(Disc 2).cue"]
#     -NoPause   do not wait for Enter at the end (unattended runs)
#
# Environment:
#   PSXRECOMP_TOOLCHAIN_DIR  use this toolchain instead of finding or downloading one
#   JOBS                     build parallelism (setup.ps1 picks one per 4 GB of RAM)
[CmdletBinding()]
param([string]$Cue, [string]$Cue2, [switch]$NoPause)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"   # Invoke-WebRequest is very slow with the progress bar
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

# Pinned toolchain: RetroPorting cmake-clang-v1, the version this release was
# built and tested with.
$TcVersion = "1.0.14"
$TcUrl = "https://github.com/RetroPortingToolKit/RetroPorting-Toolchains/releases/download/v$TcVersion/cmake-clang-v1-windows-x64.zip"
$TcSha256 = "28da9742385e7ff875b3d9311e8ed89dbdc84f27b6ecba2bc0d0acc11f6d2b4d"
$TcSize = 209497009

function Step([string]$m) { Write-Host "== $m ==" -ForegroundColor Cyan }
function Fail([string]$m) {
    Write-Host "install: $m" -ForegroundColor Red
    if (-not $NoPause) { Read-Host "Press Enter to close" | Out-Null }
    exit 1
}

Write-Host ""
Write-Host "Chronicles of the Sword Recompiled - build from your own discs" -ForegroundColor Yellow
Write-Host "This kit contains no game code or data. It needs your own Chronicles of the"
Write-Host "Sword (USA) disc images (.cue + .bin) and builds the game on this PC (a few minutes)."
Write-Host ""

# --- file dates -----------------------------------------------------------
# A zip made in another time zone can unpack with dates in the future; CMake
# and Ninja then re-run configure forever ("Re-running CMake..."). Bring any
# such file back to now. Skips the downloaded toolchain and the build output.
Step "File dates"
$now = Get-Date
$future = @(Get-ChildItem -LiteralPath $Root -Recurse -File -Force -ErrorAction SilentlyContinue |
    Where-Object { $_.LastWriteTime -gt $now -and $_.FullName.Substring($Root.Length) -notmatch '^\\(toolchain|build-release|build-recompiler|ChroniclesOfTheSword)\\' })
foreach ($f in $future) { try { $f.LastWriteTime = $now } catch { } }
Write-Host "  $($future.Count) file(s) had future dates"

# --- toolchain ------------------------------------------------------------
Step "Toolchain"
function Test-Toolchain([string]$d) { $d -and (Test-Path "$d\bin\cmake.exe") -and (Test-Path "$d\python\python.exe") }
$tc = $null
foreach ($cand in @($env:PSXRECOMP_TOOLCHAIN_DIR, (Join-Path $Root "toolchain"), "$env:USERPROFILE\retcomm-toolchain")) {
    if (Test-Toolchain $cand) { $tc = $cand; break }
}
if ($tc) {
    Write-Host "  using $tc"
} else {
    $tc = Join-Path $Root "toolchain"
    $zip = Join-Path $Root "toolchain-download.zip"
    Write-Host "  downloading cmake-clang-v1 $TcVersion ($([math]::Round($TcSize / 1MB)) MB)..."
    Write-Host "  from $TcUrl"
    try {
        # curl.exe ships with Windows 10 1803+ and shows progress; fall back to Invoke-WebRequest.
        if (Get-Command curl.exe -ErrorAction SilentlyContinue) {
            & curl.exe -L --fail --retry 3 -o $zip $TcUrl
            if ($LASTEXITCODE -ne 0) { throw "curl exited $LASTEXITCODE" }
        } else {
            Invoke-WebRequest -Uri $TcUrl -OutFile $zip -UseBasicParsing
        }
    } catch { Fail "toolchain download failed: $_" }
    Write-Host "  checking SHA-256..."
    $h = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLower()
    if ($h -ne $TcSha256) { Remove-Item $zip -Force; Fail "toolchain download is corrupt (SHA-256 $h). Run again." }
    Write-Host "  unpacking..."
    $tmp = Join-Path $Root "toolchain-unpack"
    if (Test-Path $tmp) { Remove-Item -Recurse -Force $tmp }
    Expand-Archive -LiteralPath $zip -DestinationPath $tmp
    # The zip holds either the toolchain itself or one top-level folder.
    $inner = $tmp
    $kids = @(Get-ChildItem $tmp)
    if ($kids.Count -eq 1 -and $kids[0].PSIsContainer) { $inner = $kids[0].FullName }
    if (Test-Path $tc) { Remove-Item -Recurse -Force $tc }
    Move-Item $inner $tc
    if (Test-Path $tmp) { Remove-Item -Recurse -Force $tmp }
    Remove-Item $zip -Force
    if (-not (Test-Toolchain $tc)) { Fail "toolchain unpacked to $tc but cmake.exe / python.exe are missing" }
    Write-Host "  installed to $tc"
}
$env:PSXRECOMP_TOOLCHAIN_DIR = $tc

# --- discs ----------------------------------------------------------------
Step "Discs"
Add-Type -AssemblyName System.Windows.Forms
function Select-Cue([string]$title, [string]$startPath) {
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title = $title
    $dlg.Filter = "CUE sheet (*.cue)|*.cue"
    if ($startPath -and (Test-Path -LiteralPath $startPath)) {
        $dlg.InitialDirectory = Split-Path -Parent $startPath; $dlg.FileName = Split-Path -Leaf $startPath
    }
    if ($dlg.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { return $null }
    return $dlg.FileName
}
if (-not $Cue) {
    $prev = $null
    $remembered = Join-Path $Root "disc.cfg"
    if (Test-Path $remembered) { $prev = (Get-Content $remembered -TotalCount 1).Trim() }
    $Cue = Select-Cue "Choose your Chronicles of the Sword (USA) DISC 1 image (.cue)" $prev
    if (-not $Cue) { Fail "no Disc 1 image chosen" }
}
Write-Host "  Disc 1: $Cue"
# Disc 2: beside Disc 1 under the usual "(Disc 1)" -> "(Disc 2)" name, else ask.
if (-not $Cue2) {
    $guess = Join-Path (Split-Path -Parent $Cue) ((Split-Path -Leaf $Cue) -replace '1(\)?\.cue)$', '2$1')
    if ($guess -ne $Cue -and (Test-Path -LiteralPath $guess)) {
        $Cue2 = $guess
    } elseif (-not $NoPause) {
        Write-Host "  Disc 2 was not found beside Disc 1. Choose it now, or cancel to skip it" -ForegroundColor Yellow
        Write-Host "  (the game asks for Disc 2 later; run this build again to add it)." -ForegroundColor Yellow
        $Cue2 = Select-Cue "Choose your Chronicles of the Sword (USA) DISC 2 image (.cue), or cancel to skip" $Cue
    }
}
$cues = @($Cue)
if ($Cue2) { $cues += $Cue2; Write-Host "  Disc 2: $Cue2" } else { Write-Host "  Disc 2: skipped" -ForegroundColor Yellow }

# --- recompile and build ------------------------------------------------
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "setup.ps1") @cues
if ($LASTEXITCODE -ne 0) { Fail "the build stopped (see the messages above)" }

# --- tidy play folder -----------------------------------------------------
# Only what the game needs, away from build-release's clutter. Rerunning keeps
# the player's settings there.
Step "Play folder"
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "make_play_folder.ps1") -Dest (Join-Path $Root "ChroniclesOfTheSword")
if ($LASTEXITCODE -ne 0) { Fail "could not make the ChroniclesOfTheSword play folder" }

# --- shortcuts to the game ------------------------------------------------
# The exe finds its disc (disc.cfg) and game.toml beside itself. The shortcut
# adds where memory cards live: %APPDATA%\chronicles-of-the-sword-recomp
# (standard 128 KB .mcd images that emulators can read), the same as
# ChroniclesOfTheSword.ps1.
Step "Shortcuts"
$exe = Get-ChildItem -Path (Join-Path $Root "ChroniclesOfTheSword") -Filter "Chronicles*.exe" -File | Select-Object -First 1
if (-not $exe) { Fail "Chronicles_of_the_Sword.exe not found in the ChroniclesOfTheSword play folder" }
$cards = Join-Path $env:APPDATA "chronicles-of-the-sword-recomp"
New-Item -ItemType Directory -Force $cards | Out-Null
function New-GameShortcut([string]$lnkPath) {
    $sh = New-Object -ComObject WScript.Shell
    $l = $sh.CreateShortcut($lnkPath)
    $l.TargetPath = $exe.FullName
    $l.Arguments = "--memcard-dir `"$cards`""
    $l.WorkingDirectory = $exe.DirectoryName
    $l.IconLocation = "$($exe.FullName),0"
    $l.Description = "Chronicles of the Sword Recompiled"
    $l.Save()
    Write-Host "  $lnkPath"
}
New-GameShortcut (Join-Path $Root "Chronicles of the Sword.lnk")
if (-not $NoPause) {
    $ans = Read-Host "  Add a Chronicles of the Sword shortcut to your desktop too? [Y/n]"
    if ($ans -notmatch '^\s*[nN]') {
        New-GameShortcut (Join-Path ([Environment]::GetFolderPath("Desktop")) "Chronicles of the Sword.lnk")
    }
}

Write-Host ""
Write-Host "Chronicles of the Sword is built. Start it with the 'Chronicles of the Sword' shortcut" -ForegroundColor Green
Write-Host "Your memory cards are in $cards." -ForegroundColor Green
if (-not $NoPause) { Read-Host "Press Enter to close" | Out-Null }
