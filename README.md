# Chronicles of the Sword — Recompiled

<a href="https://recomplauncher.com/game/chroniclesoftheswordrecompilation"><picture><source media="(prefers-color-scheme: dark)" srcset="https://recomplauncher.com/assets/press/launcher/badge-light.svg"><img alt="Get it on RecompLauncher" src="https://recomplauncher.com/assets/press/launcher/badge-dark.svg" height="48"></picture></a>
<a href="https://quiverlauncher.com/apps/chronicles-of-the-sword-chronicles-of-the-sword-recompilation">
  <img src="https://quiverlauncher.com/badges/available-on-quiver.png" alt="Available on Quiver Launcher" height="56" />
</a>

A native PC build of *Chronicles of the Sword* (PlayStation, USA, 2 discs,
SCUS-94700 / SCUS-94701). The game's MIPS executable is statically recompiled
to C by [psxrecomp](https://github.com/RetroPortingToolKit/psxrecomp) and
linked against a runtime that stands in for the console hardware. It is an
ordinary Windows program, not an emulator.

**This repository contains no game data.** No disc images, no extracted
executables, no BIOS, no recompiled code. You build everything from your own
copy of the game.

## Status

| Area | State |
| --- | --- |
| Boot, logos, intro movies (STR/MDEC) | works |
| Title menu, new game | works |
| Room exploration, characters, dialogue | works in scripted tests |
| Speech and music (XA) | plays in game |
| Title cards between movies | fixed: they no longer flash black |
| Disc swap (Ctrl+L / F10 → Disc) | the game's "Please insert COTS disc n and press X" prompt appears for the wrong disc and play resumes after the right disc + X (tested in scripted runs); playing through to Disc 2 not yet tested |
| Memory card saves | not yet tested |
| Long unattended soak | not yet run |
| Widescreen | not possible: rooms are fixed 640x240 pre-rendered images with nothing beyond the 4:3 frame. Shown 4:3 with side bars |
| Fullscreen | Alt+Enter / Ctrl+F |
| Platforms | Windows 10/11 x64 only so far |

Both discs carry the same executable (`SCUS_947.00` and `SCUS_947.01` are
byte-identical), so one build plays both. The game streams rooms, movies,
speech and music from the disc image at run time.

## Quick start: release kit (Windows 10/11 x64)

The [Releases](https://github.com/Blake20039/ChroniclesOfTheSwordRecompilation/releases)
page has a build kit, `ChroniclesOfTheSword-<version>-Windows-x64-kit.zip`. Like
this repository it holds no game code; it builds the game from your discs
without Git or any manual setup.

1. Unzip it to a short path, for example `C:\Games\ChroniclesOfTheSword`.
2. Run **Build Chronicles of the Sword.bat** and choose your Disc 1 `.cue`
   (see the disc requirements below). Disc 2 is found automatically when it
   sits beside Disc 1, otherwise you are asked for it. The first run downloads
   the RetroPorting toolchain (about 200 MB, checked by SHA-256) into the
   kit's `toolchain\` folder, then runs `scripts\setup.ps1`.
3. Start the game with the **Chronicles of the Sword** shortcut the build made
   (in the kit folder, and on the desktop if you said yes).

The build copies just what the game needs into the kit's
`ChroniclesOfTheSword\` folder (`scripts\make_play_folder.ps1`), including
small cue sheets that point at your disc images for the in-game disc swap.
Your settings live there, and the shortcut keeps memory cards in
`%APPDATA%\chronicles-of-the-sword-recomp\`. Running the build again replaces
the game files and keeps your settings. The folder holds code compiled from
your disc: it is for your own use, do not share it.

### RecompLauncher

[RecompLauncher](https://recomplauncher.com/game/chroniclesoftheswordrecompilation)
reads `recomplauncher.json` at the top of the kit. Its Easy Setup asks for both
`.cue` files, checks their serials, then runs the build as a windowless setup
step (`Build Chronicles of the Sword.bat -Prepare`). The build runs again after
each new release; otherwise it finishes at once.

- Play goes straight into the game. For controls, video options and mods, set
  **The game's own window** to *Show it first* on the game's page.
- When the game asks for the other disc, press Ctrl+L or F10 as usual. Keep both
  disc images where they are: the game reads them while you play.
- Memory cards are in the game's `recompdata\saves` folder. To use cards from
  the shortcut version, copy them from
  `%APPDATA%\chronicles-of-the-sword-recomp`.
- Windows only, like the kit. The setup step has not been tried under Proton.

### Publishing a release (maintainers)

1. Bump `VERSION` and commit.
2. Tag `v<VERSION>` and push the tag. `.github/workflows/release.yml` checks
   out the repo with its submodules, runs `scripts/package_kit.py` (which
   refuses to package anything that looks like game data) and publishes the
   kit zip as a GitHub Release. Running the workflow by hand from the Actions
   tab builds the zip as a workflow artifact without releasing.

`python scripts/package_kit.py` builds the same zip locally into `dist\`.

The rest of this file is for building from a git checkout.

## Requirements (Windows 10/11 x64)

- Your own dump of *Chronicles of the Sword (USA)*, both discs as `.cue` +
  `.bin`. SHA-1 of each disc's data track (Track 01):
  - Disc 1: `6db983bd52d6dc30700c01124d6d095bdc5deb63`
  - Disc 2: `ba207bdf15f30114db23bf7356aa64b35feedd75`
- Git for Windows, to clone the repository: `winget install Git.Git`
- The RetroPorting toolchain (clang, CMake, Ninja, Python, SDL3): download
  `cmake-clang-v1-windows-x64.zip` from
  [RetroPorting-Toolchains releases](https://github.com/RetroPortingToolKit/RetroPorting-Toolchains/releases)
  and unzip it to `%USERPROFILE%\retcomm-toolchain` (or set
  `PSXRECOMP_TOOLCHAIN_DIR`).
- Several GB of free disk and 8 GB+ RAM.

No BIOS dump is needed: the build uses the bundled open-source OpenBIOS.

## Build

```powershell
git clone --recurse-submodules https://github.com/Blake20039/ChroniclesOfTheSwordRecompilation.git
cd ChroniclesOfTheSwordRecompilation
powershell -ExecutionPolicy Bypass -File scripts\install-hooks.ps1
powershell -ExecutionPolicy Bypass -File scripts\setup.ps1 "D:\Games\Chronicles of the Sword (USA) (Disc 1).cue" "D:\Games\Chronicles of the Sword (USA) (Disc 2).cue"
```

`setup.ps1` builds the recompiler, checks your discs against the known
release, extracts the executable into `disc\` and checks its SHA-1,
recompiles it into `generated\`, builds the game into `build-release\`, and
records where your discs are so the game can stream from them and switch to
Disc 2. Disc 2 is optional at setup time. All of those folders are gitignored.

| Variable | Effect |
| --- | --- |
| `JOBS` | build parallelism. Default: one job per 4 GB of RAM. Too many jobs runs out of memory, and the compiler then dies without a message. |
| `COTS_SKIP_VERIFY=1` | skip the SHA-1 checks (other revisions; untested) |
| `PSXRECOMP_FRAMEWORK` | build against another psxrecomp checkout |
| `PSXRECOMP_TOOLCHAIN_DIR` | toolchain location |
| `BUILD_DIR` | build folder (default `build-release`) |

## Play

```powershell
.\ChroniclesOfTheSword.ps1
```

The launcher window opens first (settings, controls, BIOS/disc check). Press
Play. Pass `--no-launcher` to go straight into the game.

| Variable | Effect |
| --- | --- |
| `COTS_DISC` | disc image to start from (default: Disc 1 as `setup.ps1` recorded it) |
| `COTS_MEMCARD_DIR` | memory card folder (default `%APPDATA%\chronicles-of-the-sword-recomp`) |

The title menu uses an on-screen pointer: move it with the D-pad and press
Cross on a choice.

## Controls

Keyboard (rebind in the launcher's Controls page or `build-release\keybinds.ini`):

| PlayStation | Key |
| --- | --- |
| D-pad | Arrow keys |
| Cross / Circle / Square / Triangle | X / S / Z / A |
| L1 / R1 / L2 / R2 | Q / W / E / R |
| Start / Select | Enter / Right Shift |

Gamepads are picked up through SDL's game-controller database (Xbox,
DualShock/DualSense, Switch Pro and others) and map by position.

## Saves

Memory cards are standard 128 KB raw images (`.mcd`), readable by emulators,
stored in `%APPDATA%\chronicles-of-the-sword-recomp` unless `COTS_MEMCARD_DIR`
says otherwise.

## Options

Runtime command-line options (pass through `ChroniclesOfTheSword.ps1`):

| Option | Effect |
| --- | --- |
| `--no-launcher` | skip the launcher |
| `--disc <cue>` | disc image |
| `--memcard-dir <dir>` | memory card folder |
| `--renderer software\|opengl\|vulkan` | renderer |
| `--capture-out <dir> --capture-every N --exit-at-frame N` | unattended run in a hidden window: write frames as PNG and exit |
| `--capture-wav <file>` | record the audio output |
| `--input-script <file>` | scripted input: lines of `<frame> BUTTON+BUTTON`, `-` releases |

`scripts\playthrough.ps1 -Out work\run1 -Frames 6000 [-InputScript <file>] [-Wav] [-DebugServer]`
wraps the capture options for debugging runs. `-DebugServer` opens the
runtime's TCP debug server on port 4395.

Volume, internal resolution, filtering and similar settings live in the
launcher and persist in `settings.toml` beside the executable.

## Contributing

- Never commit game data. The pre-commit hook (`scripts\install-hooks.ps1`)
  refuses disc images, executables, saves, dumps, anything under
  `generated\`/`disc\`/`build*\`/`work\`, and any file over 2 MB.
- Never edit `generated\`. Fix the seed list (`seeds\ghidra_funcs.txt`),
  `game.toml`, or the framework, then regenerate.
- Framework fixes go to the psxrecomp submodule on branch
  `feature/chronicles-of-the-sword-support`; commit and push them there
  first, then commit the new submodule pointer here.

## Legal

Not affiliated with or endorsed by Psygnosis, Synthetic Dimensions or Sony
Interactive Entertainment. You must supply your own legally obtained copy of
the game. psxrecomp is licensed under PolyForm Noncommercial 1.0.0 (see
`psxrecomp\LICENSE` and `psxrecomp\PERMISSIONS.md`); this project is
noncommercial.
