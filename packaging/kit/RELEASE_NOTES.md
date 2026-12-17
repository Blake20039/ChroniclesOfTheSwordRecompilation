**Windows 10/11 x64 build kit.** It contains no game code or data: it builds Chronicles of the Sword from your own disc images.

1. Download `ChroniclesOfTheSword-@VERSION@-Windows-x64-kit.zip` and unzip it to a short path (for example `C:\Games\ChroniclesOfTheSword`).
2. Double-click **Build Chronicles of the Sword.bat** and choose your Chronicles of the Sword (USA, SCUS-94700) **Disc 1** `.cue`. Disc 2 is picked up automatically when it sits beside Disc 1; otherwise you are asked for it. The first build downloads the build tools (about 200 MB) and takes a few minutes.
3. Start the game with the **Chronicles of the Sword** shortcut (kit folder, or desktop if you said yes). It opens `ChroniclesOfTheSword\Chronicles_of_the_Sword.exe`: a tidy folder with just the game and your settings. Memory cards go to `%APPDATA%\chronicles-of-the-sword-recomp`.

When the game asks for the other disc, press **Ctrl+L** or **F10**, choose the disc on the **Disc** page, select **Insert disc and resume**, then press X.

Git and other installs are not needed. Updating: see `START_HERE.txt` to keep your settings.

**New in 0.1.3**

- The build works in folders with accented or non-English letters (for example `C:\Users\José`), also when you start it by double-click. 0.1.2 fixed this only for RecompLauncher.
