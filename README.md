# Steam-Tracked Clementine Launcher

A lightweight Windows batch-file helper for launching **Phantasy Star Universe: Clementine** through its normal launcher while keeping Steam's play session active until the actual game process exits.

This project addresses a few practical problems that can occur when trying to add Clementine to Steam using generic launch scripts.

## What problem does this solve?

Clementine has two separate executables involved in a normal launch:

- `online.exe` — the Clementine launcher used to start the game.
- `PSUC.exe` — the actual game process that runs after launch.

Steam's non-Steam shortcut needs a process to remain active if it is to continue showing the game as running. If Steam starts only the launcher and that launcher exits after handing off to the game, Steam may stop tracking the session too early. This helper keeps a command window alive, waits for `PSUC.exe` to appear, and then monitors it until it closes.

There is also a working-directory issue. Steam shortcuts can start with `C:\Windows\System32` as their working directory. If Clementine is launched without explicitly changing to its own installation folder, files or other runtime data can be written relative to the wrong directory. The launcher script therefore changes to the configured Clementine folder before starting `online.exe`.

These details matter because generic scripts found online may:
- launch the game executable directly instead of using Clementine's launcher;
- assume the current working directory is already the game folder;
- monitor the launcher process rather than the actual game process; or
- exit before the game closes, causing Steam's play tracking to end prematurely.

This project is designed around the tested Clementine launch arrangement rather than assuming every game behaves the same way.

## How it works

1. `Setup.bat` asks for the folder containing `online.exe`.
2. It verifies that `online.exe` exists and generates a local `config.bat`.
3. It creates or updates a desktop shortcut.
4. The user adds `cmd.exe` to Steam as a Non-Steam Game and supplies the provided launch options.
5. `SteamTrackedLauncher.bat` loads the configuration, changes to the Clementine installation directory, and starts `online.exe`.
6. The script waits for `PSUC.exe`, then keeps running until that process closes.
7. When the game exits, the batch script exits and Steam's tracking session ends.

## Requirements

- Windows
- Phantasy Star Universe: Clementine installed
- The Clementine installation folder must contain `online.exe`
- Steam, if Steam play-session tracking is desired

No additional runtime, Python installation, or third-party utility is required. The setup uses Windows PowerShell and the built-in Windows Script Host shortcut object.

## Installation

1. Download or clone this repository.
2. Extract the files to a folder that will stay in place, for example:
   `C:\SteamTrackedClementine`
3. Run `Setup.bat`.
4. Enter the full path to the Clementine folder when prompted, for example:
   `E:\Games\Other\PSUClementine`
5. Setup creates `config.bat` and a desktop shortcut.

You can run `Setup.bat` again later. It validates the saved configuration and lets you keep it or enter a different installation folder. If Clementine is moved, rerun setup and provide its new folder.

## Add it to Steam

Steam needs to launch `cmd.exe`, not the Clementine executable directly. The command window runs the tracking script and stays open for the lifetime of the game.

1. Open Steam.
2. Choose **Games → Add a Non-Steam Game to My Library**.
3. Select **Browse** and navigate to:
   `C:\Windows\System32\cmd.exe`
4. Add it to the library.
5. Rename the new Steam entry to **Phantasy Star Universe Clementine**.
6. Right-click the entry and choose **Properties**.
7. Set the following fields:

**Target**
```text
C:\Windows\System32\cmd.exe
```

**Start In**
```text
C:\Windows\System32
```

**Launch Options**

Replace the example path below if you extracted the project somewhere else:

```text
/c call "C:\SteamTrackedClementine\SteamTrackedLauncher.bat"
```

8. Close Properties and launch the game from Steam.

The desktop shortcut created by setup uses the same tracking script. It is useful for testing without Steam.

## Configuration

`config.bat` is generated locally by `Setup.bat`. It contains the Clementine installation path and process name:

- `GameExecutable` — path to `online.exe`
- `GameProcess` — `PSUC.exe`
- `GameWorkingDirectory` — Clementine's installation folder

Do not commit your generated `config.bat` to a public repository. It is excluded by `.gitignore`. `config.example.bat` is included as a template.

## Troubleshooting

### The setup script asks for the installation folder again

Make sure the folder you enter is the one that directly contains `online.exe`, not a parent folder or a shortcut.

### Clementine starts, but Steam does not show it as running

Confirm that the Steam shortcut's Target is `C:\Windows\System32\cmd.exe`, and that Launch Options point to the correct `SteamTrackedLauncher.bat` path. Also confirm that the script is able to detect `PSUC.exe` in Task Manager.

### Steam stops tracking before the game closes

The script monitors `PSUC.exe`, not `online.exe`. If the actual game process name changes in a future Clementine release, update `GameProcess` in the generated configuration.

### Files or runtime data appear in the wrong folder

Confirm that `GameWorkingDirectory` in `config.bat` points to the folder containing `online.exe`. The launcher explicitly changes to this folder before starting Clementine.

### The tracking window keeps waiting

The script waits until a process named `PSUC.exe` appears. If the game fails to start, the window will continue waiting. Check that `online.exe` can launch Clementine normally outside Steam before troubleshooting Steam integration.

## Current limitations

- This is a Clementine-specific helper, not a universal launcher for every Steam game.
- The monitor checks for the process name `PSUC.exe`. It does not distinguish between multiple running instances of that same process.
- If the game process never starts, the script continues waiting; close the command window manually if launch has failed.
- The scripts do not modify Clementine files or game settings.

## License

MIT. See [LICENSE](LICENSE).
