# Alloy Performance Toolkit

**[Download the Mac installer (.zip)](https://github.com/woahitsraj/alloy-performance-toolkit/releases/latest/download/Alloy-Performance-Toolkit.zip)** · [Release notes and checksums](https://github.com/woahitsraj/alloy-performance-toolkit/releases/latest)

Apple silicon · macOS 15+ · No Terminal, developer tools or Python required.

Adds frame generation, input latency, shader caching and local save backups to the Compatibility tab in Mac Steam. The toolkit uses Alloy's DXMT libraries with the NotProton CrossOver runner. No game files, runtime binaries or saves are bundled.

Install once. The controls appear automatically for existing and future games on the supported runner. Steam remembers each game's choices independently. A new game starts with the toolkit features off.

## Install

Use an **Apple silicon Mac running macOS 15 or later**. The toolkit targets x86-64 Windows DirectX 10/11 games. The installer expects the specific builds below. Native Mac games, FEX and DirectX 12 are outside the tested setup. Use only with trusted games that allow plugins. Avoid anti-cheat games.

### 1. Prepare your Mac

1. Install [Steam for Mac](https://store.steampowered.com/about/), [CrossOver 26.3](https://www.codeweavers.com/crossover) and [NotProton 1.3.1](https://github.com/NotProtonNot/NotProton/releases/tag/v1.3.1). Complete NotProton setup with the **CrossOver 26.3.0.39832 Rosetta** runner. Check that the runner appears in Steam under **Settings → Compatibility**.
2. Download [Alloy 3.x](https://github.com/FlakeIdea/alloy/releases/latest) and put `Alloy.app` in `/Applications`. Open Alloy and choose **Setup → Install Everything** to download its engine and set up Rosetta. The toolkit picks the newest complete Alloy 3.x DXMT engine for CrossOver 26.3 (3.0.2 or later). After an engine upgrade, reopen the toolkit and click **Update** to use it. Keep Alloy installed. You can skip installing Windows Steam and adding games in Alloy.
3. Close any games, wait for Steam Cloud to finish syncing, then choose **Steam → Quit Steam**.

### 2. Install the plugin

1. **[Download Alloy Performance Toolkit](https://github.com/woahitsraj/alloy-performance-toolkit/releases/latest/download/Alloy-Performance-Toolkit.zip)**. If you see a ZIP in Downloads, double-click it to extract the app.
2. Open **Alloy Performance Toolkit** and click **Install**. The installer checks your setup and registers the plugin in your own NotProton folder. You can keep the installer in Downloads or move it to Applications.
3. Click **Open Steam** and [configure a game](#configure-in-steam).

**First open** · The release installer is signed with Developer ID and notarized by Apple. macOS may still ask you to confirm that you want to open a downloaded app.

### Update

Quit Steam, [download the latest installer](https://github.com/woahitsraj/alloy-performance-toolkit/releases/latest/download/Alloy-Performance-Toolkit.zip), open the new copy and click **Update**. This also upgrades the original source installation. It keeps save archives, shader copies and Steam settings. If you previously specified a custom save folder, confirm that automatic detection includes it.

### Troubleshooting

- **Missing Alloy library or runtime**. Put Alloy 3.x in Applications and let **Setup → Install Everything** finish. If an older toolkit reports that winemetal.so is missing after setup, use the latest toolkit installer. Reconnect any external drive that holds your runtimes.
- **Missing NotProton CrossOver runner**. Check the build and Rosetta selection in NotProton. Installing CrossOver by itself does not create the runner.
- **No Alloy controls**. Fully quit and reopen Steam. Check that the game uses the Windows version and the supported NotProton runner. Choose DXMT under **Graphics** to reveal the graphics controls.

## Configure in Steam

1. In **Library**, right-click a game and choose **Properties → Compatibility**.
2. If needed, enable **Force the use of a specific Steam Play compatibility tool**. Select **NotProton 26.3** (Rosetta). Switching a native Mac title to its Windows version can trigger a download. Under **Graphics**, select **Alloy DXMT**. Enabling a toolkit graphics option on regular DXMT also requests the Alloy variant.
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

The last four controls come from NotProton. Frame generation may pause automatically. To check frame generation, use Finder’s **Go → Go to Folder** to open `~/Library/Application Support/notproton/launchers`. In the game’s Steam App ID folder, open `notproton-wine.log` and search for `[Alloy] Frame generation`. “Made” counts generated frames. “Shown” counts displayed frames. These logs do not measure controller latency.

## Automatic detection and recovery

NotProton supplies the Steam App ID, install directory and launch target. Frame generation checks executable paths within the game's install directory, including nested game executables. Shader copies are grouped by App ID and launch executable in `~/Library/Application Support/notproton/alloy/Shaders`. Launchers that start a different executable can use a separate shader cache. The live DXMT cache can be shared by games with identical executable names.

**Check the first ZIP before relying on backups.** The toolkit looks for common save folders, file names, extensions and Steam Auto-Cloud markers in Saved Games, Documents and AppData inside the game's Wine user profile. It skips linked directories and common caches. Unusual formats, saves outside the prefix, registry-only saves and Steam Cloud-only files may be missed. Snapshots can include supporting files such as settings.

1. Quit the game, let Steam Cloud finish, then quit Steam. Copy your current saves somewhere safe.
2. In Finder, press **Shift-Command-G** and open `~/Library/Application Support/notproton/alloy/Backups`. Choose the Steam App ID folder. The newest ZIP sorts last.
3. Extract the ZIP separately. New archives use paths relative to `steamapps/compatdata/<AppID>/pfx/drive_c/users/steamuser` in the game's Steam library. Older archives start at the previously configured save folder. Copy only the files you want to recover into their corresponding locations.

Restoring saves is manual. If Steam Cloud asks which version to keep, check the timestamps carefully.

## Switch back or uninstall

For each game using the toolkit, turn off backups, caching and frame generation, choose **Game default** for input latency and select a standard graphics backend. Switching to D3DMetal hides the DXMT controls. Quit Steam, open [Alloy Performance Toolkit](https://github.com/woahitsraj/alloy-performance-toolkit/releases/latest/download/Alloy-Performance-Toolkit.zip) again and click **Uninstall**. Reopen Steam. Save archives, shader copies and the graphics snapshot remain on disk.

## Development

Build and test on an Apple silicon Mac with Swift 6 and Apple’s Command Line Tools.

```sh
./scripts/build.sh 0.0.0
./scripts/test.sh
```

This creates an ad hoc signed app and ZIP in `build/`. Tests use a temporary NotProton installation. The optional `./toolkit.py check` command verifies installed files and prints game statistics for developers with Python 3.

### Publishing a release

On the signing Mac, start with a clean checkout of the published main branch. Authenticate the GitHub CLI and set `SIGN_ID` to the Developer ID Application identity. For notarization, configure a Keychain profile with `xcrun notarytool store-credentials` and set `NOTARY_PROFILE` to its name. Publishing requires notarization. The installer is stapled before packaging and verified again after extraction.

Run `./scripts/release.sh 0.1.1` with the next version. It signs and tests the build locally, uploads the ZIP and SHA-256 checksum to a draft, and pushes the version tag. [GitHub Actions](.github/workflows/release.yml) verifies the target commit, version, checksum, Developer ID team and architectures, then runs installation tests before publishing. The signing key stays on the Mac. To retry a failed verification, run the Mac installer workflow on main with the existing draft tag. The build inputs must still match that tag. Forks must change the team ID in [the signature check](scripts/test.sh) to their own.

The native adapter combines the queue limit with NotProton's DXMT settings and locates Metal when the Steam overlay is present. It uses an internal Alloy entry point that may change on updates. See [Alloy](https://github.com/FlakeIdea/alloy) and [NotProton](https://github.com/NotProtonNot/NotProton).

## License

Alloy Performance Toolkit is licensed under the [GNU General Public License, version 3 only](LICENSE) (`GPL-3.0-only`).

This is an independent community project. Alloy, NotProton, CrossOver and their runtime components are distributed separately under their own licenses.
