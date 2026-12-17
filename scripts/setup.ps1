# One-command setup: build the recompiler, extract and verify the game's
# executable from YOUR disc images, recompile it, and build the game.
#
#   powershell -ExecutionPolicy Bypass -File scripts\setup.ps1 "C:\path\Chronicles of the Sword (USA) (Disc 1).cue" ["...(Disc 2).cue"]
#
# Disc 1 is required (it holds the boot executable). Disc 2 is optional here;
# when given it is verified too and recorded so the game can switch to it.
#
# Environment:
#   PSXRECOMP_TOOLCHAIN_DIR  RetroPorting cmake-clang toolchain (default %USERPROFILE%\retcomm-toolchain)
#   PSXRECOMP_FRAMEWORK      use another psxrecomp tree instead of the psxrecomp/ submodule
#   JOBS                     build parallelism (default: one job per 4 GB of RAM, capped at cores)
#   COTS_SKIP_VERIFY=1       skip SHA-1 checks (other disc revisions; untested)
#   BUILD_DIR                build directory (default build-release; gitignored)
[CmdletBinding()]
param([Parameter(Mandatory = $true, ValueFromRemainingArguments = $true)][string[]]$Cue)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root
# CMake writes long build commands to UTF-8 .bat files, and cmd reads those in the
# console's code page: without this the build fails in folders with accented letters.
try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false } catch { }

# Known release: Chronicles of the Sword (USA), SCUS-94700 / SCUS-94701.
# Two discs, each one data track plus CD-DA audio tracks. Both discs carry the
# same executable under a different name (SCUS_947.00 / SCUS_947.01).
$KnownTrackSha1 = @(
    "6db983bd52d6dc30700c01124d6d095bdc5deb63",   # Disc 1 Track 01
    "ba207bdf15f30114db23bf7356aa64b35feedd75"    # Disc 2 Track 01
)
$KnownExeSha1 = @{
    "SCUS_947.00" = "45ddc121f1036d497bece22ab9824b589c454098"
    "SCUS_947.01" = "45ddc121f1036d497bece22ab9824b589c454098"
}

function Step([string]$m) { Write-Host "== $m ==" -ForegroundColor Cyan }
function Fail([string]$m) { Write-Host "setup: $m" -ForegroundColor Red; exit 1 }
# Exit 11 or 12: Disc 1 or Disc 2 is missing, damaged or not the known release
# (scripts\install.ps1 asks for that one again).
function FailDisc([int]$n, [string]$m) { Write-Host "setup: $m" -ForegroundColor Red; exit (10 + $n) }
function Run([string]$exe, [string[]]$argv) {
    & $exe @argv
    if ($LASTEXITCODE -ne 0) { Fail "$exe $($argv -join ' ') exited $LASTEXITCODE" }
}

# --- toolchain ------------------------------------------------------------
$tc = if ($env:PSXRECOMP_TOOLCHAIN_DIR) { $env:PSXRECOMP_TOOLCHAIN_DIR } else { "$env:USERPROFILE\retcomm-toolchain" }
if (-not (Test-Path "$tc\bin\cmake.exe")) {
    Fail "toolchain not found at $tc. Download cmake-clang-v1-windows-x64.zip from https://github.com/RetroPortingToolKit/RetroPorting-Toolchains/releases and unzip it there (or set PSXRECOMP_TOOLCHAIN_DIR)."
}
$env:PSXRECOMP_TOOLCHAIN_DIR = $tc; $env:RETCOMM_TOOLCHAIN_DIR = $tc
$gitBin = @("C:\Program Files\Git\cmd", "C:\Program Files\Git\bin") -join ";"
# Toolchain bin first: a foreign libstdc++ earlier on PATH breaks the tools
# (psxrecomp/docs/WINDOWS_TOOLCHAIN_TRAPS.md).
$env:Path = "$tc\bin;$tc\python;$gitBin;$env:Path"
$env:CC = "$tc\bin\clang.exe"; $env:CXX = "$tc\bin\clang++.exe"
$env:AR = "$tc\bin\llvm-ar.exe"; $env:RANLIB = "$tc\bin\llvm-ranlib.exe"
$env:RETCOMM_PYTHON = "$tc\python\python.exe"
$env:PYTHONHOME = $null; $env:PYTHONPATH = $null; $env:PYTHONNOUSERSITE = "1"
$env:ZLIB_ROOT = "$tc\deps"; $env:SDL3_DIR = "$tc\deps\lib\cmake\SDL3"
$Python = "$tc\python\python.exe"

$jobs = $env:JOBS
if (-not $jobs) {
    $gb = [math]::Floor((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
    $jobs = [math]::Max(1, [math]::Min([math]::Floor($gb / 4), [Environment]::ProcessorCount))
}
$env:CMAKE_BUILD_PARALLEL_LEVEL = "$jobs"
$BuildDir = if ($env:BUILD_DIR) { $env:BUILD_DIR } else { "build-release" }
$skip = $env:COTS_SKIP_VERIFY -eq "1"

# --- framework ------------------------------------------------------------
Step "Framework"
if ($env:PSXRECOMP_FRAMEWORK) {
    $Fw = (Resolve-Path $env:PSXRECOMP_FRAMEWORK).Path
    Write-Host "  using PSXRECOMP_FRAMEWORK=$Fw"
} else {
    $Fw = Join-Path $Root "psxrecomp"
    if (-not (Test-Path "$Fw\runtime\runtime.cmake") -or -not (Test-Path "$Root\recomp-ui\src")) {
        if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Fail "git not found (install Git for Windows) and psxrecomp/ or recomp-ui/ is missing" }
        Write-Host "  fetching submodules"
        Run git @("-C", $Root, "submodule", "update", "--init", "--recursive")
    }
}
# The recompiler itself, as the framework's tools/ci/build_emitters.sh builds
# it, but without bash: players may not have Git, the toolchain's busybox bash
# cannot run that script, and Git's bash hands CMake /e/... paths when a folder
# name starts with "~".
$tcFwd = $tc.Replace("\", "/")
Run "$tc\bin\cmake.exe" @("-S", "$Fw\recompiler".Replace("\", "/"), "-B", "build-recompiler", "-G", "Ninja",
    "-DCMAKE_BUILD_TYPE=Release", "-DPSXRECOMP_STATIC_CLI=ON",
    "-DCMAKE_C_COMPILER=$tcFwd/bin/clang.exe", "-DCMAKE_CXX_COMPILER=$tcFwd/bin/clang++.exe")
Run "$tc\bin\cmake.exe" @("--build", "build-recompiler", "--target", "psxrecomp-game", "psxrecomp-bios", "-j$jobs")

# --- discs ----------------------------------------------------------------
if ($Cue.Count -gt 2) { Fail "at most two discs (got $($Cue.Count))" }
$DiscDir = Join-Path $Root "disc"
$Cues = @()
for ($i = 0; $i -lt $Cue.Count; $i++) {
    $n = $i + 1
    Step "Disc $n"
    if (-not (Test-Path -LiteralPath $Cue[$i])) { FailDisc $n "cue not found: $($Cue[$i])" }
    $abs = (Resolve-Path -LiteralPath $Cue[$i]).Path
    $trackLine = Select-String -LiteralPath $abs -Pattern 'FILE\s+"(.+)"' | Select-Object -First 1
    if (-not $trackLine) { FailDisc $n "no FILE line in $abs" }
    $bin = Join-Path (Split-Path -Parent $abs) $trackLine.Matches[0].Groups[1].Value
    if (-not (Test-Path -LiteralPath $bin)) { FailDisc $n "data track missing: $bin" }
    if (-not $skip) {
        Write-Host "  hashing data track (SHA-1)..."
        $h = (Get-FileHash -LiteralPath $bin -Algorithm SHA1).Hash.ToLower()
        if ($h -ne $KnownTrackSha1[$i]) { FailDisc $n "disc $n data track SHA-1 $h is not the known USA release ($($KnownTrackSha1[$i])). Pass Disc 1 first. Set COTS_SKIP_VERIFY=1 to try anyway." }
        Write-Host "  data track OK"
    }
    # Disc 1's executable is the one recompiled (disc/); later discs only verify.
    $out = if ($n -eq 1) { $DiscDir } else { Join-Path $DiscDir "disc$n" }
    $lines = & $Python -I (Join-Path $PSScriptRoot "extract_disc.py") $abs --out $out
    if ($LASTEXITCODE -ne 0) { FailDisc $n "extract_disc.py failed on disc $n" }
    foreach ($l in $lines) {
        Write-Host "  $l"
        $parts = $l -split ' '
        if ($parts[0] -eq "boot" -or $skip) { continue }
        $want = $KnownExeSha1[$parts[0]]
        if (-not $want) { FailDisc $n "unexpected executable $($parts[0]) on disc $n; set COTS_SKIP_VERIFY=1 to continue" }
        if ($parts[1] -ne $want) { FailDisc $n "$($parts[0]) SHA-1 $($parts[1]) != $want" }
    }
    $Cues += $abs
}
$CueAbs = $Cues[0]

# --- recompile ------------------------------------------------------------
# game.toml carries a portable placeholder for the disc; the real path is
# passed on the command line and recorded in disc.cfg.
Step "Recompile (generate)"
Run $Python @("$Fw\psxrecomp_cli.py", "generate", "--config", "game.toml", "--project-root", ".", "--disc", $CueAbs)

# --- build ----------------------------------------------------------------
Step "Build ($jobs jobs) -> $BuildDir"
$rebuild = @("$Fw\psxrecomp_cli.py", "rebuild", "--config", "game.toml", "--project-root", ".", "--build-dir", $BuildDir, "--no-pgo")
if ($env:PSXRECOMP_FRAMEWORK) { $rebuild += @("--cmake-extra", "-DPSXRECOMP_ROOT=$Fw") }
Run $Python $rebuild

# --- remember the discs so the game streams data / CD audio / movies from them --
$exe = Get-ChildItem -Path $BuildDir -Filter "Chronicles*.exe" -File | Select-Object -First 1
if (-not $exe) { Fail "built executable not found in $BuildDir" }
$cfgText = $CueAbs + "`n"
[IO.File]::WriteAllText((Join-Path $exe.DirectoryName "disc.cfg"), $cfgText)
[IO.File]::WriteAllText((Join-Path $Root "disc.cfg"), $cfgText)

# game.toml's disc roster names disc/<Redump name>.cue relative to itself (portable,
# committed). Write those as small local cue sheets whose FILE lines point at
# your images, beside the source game.toml and the staged copy in the build.
foreach ($dir in @($Root, $exe.DirectoryName)) {
    $d = Join-Path $dir "disc"
    New-Item -ItemType Directory -Force $d | Out-Null
    for ($i = 0; $i -lt $Cues.Count; $i++) {
        $src = $Cues[$i]; $srcDir = Split-Path -Parent $src
        $text = (Get-Content -LiteralPath $src) | ForEach-Object {
            if ($_ -match '^\s*FILE\s+"(.+)"\s+(\S+)\s*$') {
                $p = $Matches[1]
                if (-not [IO.Path]::IsPathRooted($p)) { $p = Join-Path $srcDir $p }
                "FILE `"$p`" $($Matches[2])"
            } else { $_ }
        }
        $name = "Chronicles of the Sword (USA) (Disc $($i + 1)).cue"
        [IO.File]::WriteAllText((Join-Path $d $name), (($text -join "`n") + "`n"))
    }
}

$left = Get-Process -Name cc1, cc1plus, clang, "clang++", ninja, cmake -ErrorAction SilentlyContinue
if ($left) { Write-Warning "compiler processes still running: $(($left | ForEach-Object { "$($_.Name)#$($_.Id)" }) -join ', ')" }

Step "Done"
Write-Host "  game: $($exe.FullName)"
Write-Host "  play: .\ChroniclesOfTheSword.ps1"
