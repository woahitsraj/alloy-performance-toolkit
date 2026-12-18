# Alloy Performance Toolkit

Per-game controls for Windows games launched from Mac Steam through NotProton. Uses the installed Alloy DXMT libraries with CrossOver's Wine runner. The project includes no game files, saves, or proprietary runtimes.

## Configure in Steam

After [installation](#install-and-extend), configure each game in the Mac Steam client.

1. In **Library**, right-click **Metaphor: ReFantazio** and choose **Properties → Compatibility**.
2. Select **NotProton 26.3** (Rosetta). Under **Graphics**, select **Alloy DXMT 3.0.2** to see frame generation, input latency and shader caching.
3. Scroll down in **Compatibility** to **Alloy Performance Toolkit** for **Back up saves automatically**.
4. Restart the game to apply changes. If the controls are missing after installation, fully quit Steam and reopen it.

| Control | Starting point on a 120 Hz Mac | What it changes |
| --- | --- | --- |
| Alloy Input Latency | Low (1 frame) | Limits how far the CPU can queue work ahead of the GPU. Try Standard (2 frames) if motion looks uneven. Game default removes the override. |
| Alloy Frame Generation | Smooth | Inserts extra frames. Low delay favors immediate input response. Off leaves the queue setting intact. |
| Keep Alloy shader cache | On | Restores missing DXMT databases and a missing Metal cache folder before launch. Refreshes the persistent copies on successful exit. |
| Back up saves automatically | On | Under Alloy Performance Toolkit. Archives the configured save folder before launch and after exit. |
| DXMT Frame Rate Limit | 60 FPS | Caps the frames the game renders. Alloy can add more when the display and GPU have room. |
| MSync | On | Enables synchronization in the Wine runner. |
| MetalFX Upscaling | Off | Try upscaling from a lower game resolution if rendered FPS struggles. |
| Metal HUD | Optional | Displays performance during play. |

The last four controls come from NotProton. Frame generation may pause automatically. Run `./toolkit.py check` for the latest DXMT settings, Alloy frame counts and backup counts. “Made” counts generated frames. “Shown” counts frames actually displayed. The startup logs do not measure controller latency.

## Install and extend

The toolkit targets macOS 15 or later on Apple silicon. The tested setup uses the Apple command line tools, NotProton 1.3.1 (Rosetta), CrossOver 26.3.0.39832 and Alloy 3.0.2 in Applications. Install the matching runtimes first. Use only with trusted offline games that allow plugins. Avoid anti-cheat games.

Quit Steam before installing. In Terminal, run the following commands.

```sh
git clone https://github.com/woahitsraj/alloy-performance-toolkit.git
cd alloy-performance-toolkit
./toolkit.py install
./toolkit.py check
```

The installer registers Metaphor and preserves the previous variant ID on upgrades. Other titles require explicit registration. For another x86-64 Windows DirectX 10/11 game, substitute its Steam App ID, actual rendering executable, and optional save folder.

```sh
./toolkit.py add APPID "/path/to/Game.exe" --saves "AppData/Roaming/Studio/Game/Saves"
```

The save path is relative to the game's Wine `drive_c/users/steamuser`. Choose only a dedicated, unlinked folder. Omit `--saves` to hide backups for that game. Registration supports up to 16 games. Reopen Steam and select NotProton 26.3 with DXMT. Enabling a toolkit graphics control requests the Alloy variant automatically on DXMT. With D3DMetal selected, those controls are inactive. Only Metaphor has been tested in-game.

## Recover a save

1. Quit the game and let Steam Cloud finish. Quit Steam. Keep a separate copy of your current saves.
2. In Finder, press **Shift-Command-G** and enter `~/Library/Application Support/notproton/alloy/Backups/2679460`. Each ZIP contains a snapshot including the Steam account subfolder. The newest timestamp sorts last. The toolkit retains three changed snapshots.
3. Extract to a separate folder. Copy only the needed save slots into the matching account folder under `~/Library/Application Support/Steam/steamapps/compatdata/2679460/pfx/drive_c/users/steamuser/AppData/Roaming/SEGA/METAPHOR/Steam`. Confirm the intended version if Steam Cloud asks about a conflict.

Restoring saves is always manual. Shader copies live in `~/Library/Application Support/notproton/alloy/Shaders`. Shader recovery leaves existing live data alone. If two games share the same executable name, DXMT can share its live cache between them.

## Switch back

Turn off backups, caching and frame generation and choose **Game default** for input latency. Clear the frame cap and choose **D3DMetal** with **DLSS** to use the CrossOver D3DMetal preset. With Steam fully quit, `python3 metaphor.py toolkit` applies the preset above and `python3 metaphor.py restore` selects a fixed D3DMetal preset. It does not recover arbitrary previous launch options. This helper accepts only the known Metaphor launch options and one matching Steam account.

To remove the controls, switch back first for every registered game, quit Steam, then run `./toolkit.py rollback`. Upgrades restore the original Metaphor plugin descriptors. Local backup archives, shader copies and the graphics snapshot remain. The helper refuses to replace modified managed files.

## Development

Run `/usr/bin/python3 -m unittest -v` to test retention and cache recovery. The native adapter combines the frame queue option with NotProton's existing DXMT settings and locates Metal when the Steam overlay is present. It uses an internal Alloy entry point that may change on updates. The installer uses the local signed Alloy library. See [Alloy](https://github.com/FlakeIdea/alloy) and [NotProton](https://github.com/NotProtonNot/NotProton).
