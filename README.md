# Alloy Performance Toolkit

Adds frame generation, input latency, shader caching and local save backups to the Compatibility tab in Mac Steam. The toolkit uses Alloy's DXMT libraries with the NotProton CrossOver runner. No game files, runtime binaries or saves are bundled.

Install once. The controls appear automatically for existing and future games on the supported runner. Steam remembers each game's choices independently. A new game starts with the toolkit features off.

## Install

Use an **Apple silicon Mac running macOS 15 or later**. The toolkit targets x86-64 Windows DirectX 10/11 games. The installer expects the specific builds below. Native Mac games, FEX and DirectX 12 are outside the tested setup. Use only with trusted games that allow plugins. Avoid anti-cheat games.

### 1. Prepare your Mac

1. Install [Steam for Mac](https://store.steampowered.com/about/), [CrossOver 26.3](https://www.codeweavers.com/crossover) and [NotProton 1.3.1](https://github.com/NotProtonNot/NotProton/releases/tag/v1.3.1). Complete NotProton setup with the **CrossOver 26.3.0.39832 Rosetta** runner. Check that the runner appears in Steam under **Settings → Compatibility**.
2. Download [Alloy 3.0.2](https://github.com/FlakeIdea/alloy/releases/tag/v3.0.2) and put `Alloy.app` in `/Applications`. Open Alloy and choose **Setup → Install Everything** to download its engine and set up Rosetta. The installer looks for the `alloy-dxmt-dx12-3.0.2-cx26.3-4` runtime. Keep Alloy installed. You can skip installing Windows Steam and adding games in Alloy.
3. In Terminal, run `xcode-select -p`. If it reports that no developer directory is active, run `xcode-select --install` and finish the installation before continuing. The toolkit uses Git, Python 3 and Clang from Apple's developer tools.
4. Finish any active game, wait for Steam Cloud to sync and quit Steam completely with **Steam → Quit Steam**.

### 2. Build and install the toolkit

Run these commands in Terminal. They create a folder in your home directory. Keep it for updates and removal. If you cloned the project elsewhere, use that folder in the commands below.

```sh
cd ~
git clone https://github.com/woahitsraj/alloy-performance-toolkit.git
cd alloy-performance-toolkit
./toolkit.py install
./toolkit.py check
```

The installer builds the adapter locally, copies graphics libraries from your Alloy installation and registers the controls under `~/Library/Application Support/notproton`. Run it as your normal user, without `sudo`.

The check should print **Alloy Performance Toolkit installed for all compatible games.** Game statistics appear after you use the toolkit. Reopen Steam and [configure a game](#configure-in-steam).

### Troubleshooting

- **Alloy library or runtime missing**. Check that Alloy is in Applications and that its engine has finished downloading. You can check the installed engine folder with `ls "$HOME/Library/Application Support/Alloy/Runtimes"`.
- **Missing NotProton CrossOver runner**. Check the build and Rosetta selection in NotProton. Installing CrossOver by itself does not create the runner.
- **No Alloy controls**. Fully quit and reopen Steam. Check that the game is using the Windows version and the supported NotProton runner. Choose DXMT under **Graphics** to reveal the graphics controls.

### Update

Quit Steam, open the folder you cloned and run the following commands.

```sh
cd ~/alloy-performance-toolkit
git pull --ff-only
./toolkit.py install
./toolkit.py check
```

The installer retires the old game list. Earlier backup archives remain readable. If you had a custom save folder, verify that automatic detection includes it.

## Configure in Steam

1. In **Library**, right-click a game and choose **Properties → Compatibility**.
2. If needed, enable **Force the use of a specific Steam Play compatibility tool**. Select **NotProton 26.3** (Rosetta). Switching a native Mac title to its Windows version can trigger a download. Under **Graphics**, select **Alloy DXMT 3.0.2**. Enabling a toolkit graphics option on regular DXMT also requests the Alloy variant.
3. Choose the options you want. Scroll down to **Alloy Performance Toolkit** for **Back up saves automatically**.
4. Restart the game to apply changes. If the controls are missing after installation, fully quit Steam and reopen it.

| Control | Suggested starting point on a 120 Hz display | Effect |
| --- | --- | --- |
| Alloy Input Latency | Low (1 frame) | Limits work queued ahead of the GPU. Try Standard (2 frames) for uneven pacing. Game default removes the override. |
| Alloy Frame Generation | Smooth | Inserts intermediate frames. Low delay favors responsiveness. Off leaves the queue setting intact. |
| Keep Alloy shader cache | On | Restores missing DXMT databases and a missing Metal cache directory before launch. Updates the copies on successful exit. |
| Back up saves automatically | On | Checks the current game's Wine prefix before launch and after exit. Retains three changed snapshots. |
| DXMT Frame Rate Limit | 60 FPS | Caps the game's real frames. Alloy can display extra frames when there is room. |
| MSync | On | Enables synchronization in the Wine runner. |
| MetalFX Upscaling | Off | Try upscaling from a lower resolution if the game struggles. |
| Metal HUD | Optional | Shows performance while playing. |

The last four controls come from NotProton. Frame generation may pause automatically. Run `./toolkit.py check` for the latest logged settings, generated frame counts and archive counts by Steam App ID. “Made” counts generated frames. “Shown” counts displayed frames. These logs do not measure controller latency.

## Automatic detection and recovery

NotProton supplies the Steam App ID, install directory and launch target. Frame generation checks executable paths within the game's install directory, including nested game executables. Shader copies are grouped by App ID and launch executable in `~/Library/Application Support/notproton/alloy/Shaders`. Launchers that start a different executable can use a separate shader cache. The live DXMT cache can be shared by games with identical executable names.

**Check the first ZIP before relying on backups.** The toolkit looks for common save folders, file names, extensions and Steam Auto-Cloud markers in Saved Games, Documents and AppData inside the game's Wine user profile. It skips linked directories and common caches. Unusual formats, saves outside the prefix, registry-only saves and Steam Cloud-only files may be missed. Snapshots can include supporting files such as settings.

1. Quit the game, let Steam Cloud finish, then quit Steam. Copy your current saves somewhere safe.
2. In Finder, press **Shift-Command-G** and open `~/Library/Application Support/notproton/alloy/Backups`. Choose the Steam App ID folder. The newest ZIP sorts last.
3. Extract the ZIP separately. New archives use paths relative to `steamapps/compatdata/<AppID>/pfx/drive_c/users/steamuser` in the game's Steam library. Older archives start at the previously configured save folder. Copy only the files you want to recover into their corresponding locations.

Restoring saves is manual. If Steam Cloud asks which version to keep, check the timestamps carefully.

## Switch back or uninstall

For each game using the toolkit, turn off backups, caching and frame generation, choose **Game default** for input latency and select a standard graphics backend. Switching to D3DMetal hides the DXMT controls. Quit Steam and run the following commands to remove the toolkit.

```sh
cd ~/alloy-performance-toolkit
./toolkit.py rollback
```

Reopen Steam. Save archives, shader copies and the graphics snapshot remain on disk.

## Development

Run `/usr/bin/python3 -m unittest -v`. The native adapter combines the queue limit with NotProton's DXMT settings and locates Metal when the Steam overlay is present. It uses an internal Alloy entry point that may change on updates. See [Alloy](https://github.com/FlakeIdea/alloy) and [NotProton](https://github.com/NotProtonNot/NotProton).

## License

Alloy Performance Toolkit is licensed under the [GNU General Public License, version 3 only](LICENSE) (`GPL-3.0-only`).

This is an independent community project. Alloy, NotProton, CrossOver and their runtime components are distributed separately under their own licenses.
