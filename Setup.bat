@ECHO OFF
SETLOCAL
TITLE Clementine Steam Launcher Setup

ECHO ==========================================
ECHO   Phantasy Star Universe Clementine Setup
ECHO ==========================================
ECHO.

IF NOT EXIST "%~dp0config.bat" GOTO ASK_FOLDER

CALL "%~dp0config.bat"

IF NOT EXIST "%GameExecutable%" GOTO INVALID_CONFIG
IF NOT EXIST "%GameWorkingDirectory%\" GOTO INVALID_CONFIG

ECHO Existing configuration found and validated.
ECHO.
ECHO Current installation:
ECHO %GameWorkingDirectory%
ECHO.
CHOICE /C YN /N /M "Keep this configuration? [Y/N] "

IF ERRORLEVEL 2 GOTO ASK_FOLDER
GOTO CREATE_SHORTCUT

:INVALID_CONFIG
ECHO Existing configuration is missing or invalid.
ECHO Please select the installation folder again.
ECHO.

:ASK_FOLDER
SET "GameFolder="
ECHO.
ECHO Enter the folder containing online.exe.
ECHO.
SET /P "GameFolder=Installation folder: "

IF NOT DEFINED GameFolder GOTO ASK_FOLDER

SET "GameFolder=%GameFolder:"=%"

IF NOT EXIST "%GameFolder%\online.exe" (
    ECHO.
    ECHO ERROR: online.exe was not found.
    ECHO Please check the installation folder.
    ECHO.
    GOTO ASK_FOLDER
)

FOR %%I IN ("%GameFolder%") DO SET "GameFolder=%%~fI"

(
    ECHO @ECHO OFF
    ECHO SET "GameName=Phantasy Star Universe Clementine"
    ECHO SET "GameExecutable=%GameFolder%\online.exe"
    ECHO SET "GameProcess=PSUC.exe"
    ECHO SET "GameWorkingDirectory=%GameFolder%"
) > "%~dp0config.bat"

IF NOT EXIST "%~dp0config.bat" (
    ECHO ERROR: Could not create config.bat.
    PAUSE
    EXIT /B 1
)

CALL "%~dp0config.bat"
ECHO.
ECHO Configuration created successfully.

:CREATE_SHORTCUT
SET "LauncherPath=%~dp0SteamTrackedLauncher.bat"
SET "ShortcutPath=%USERPROFILE%\Desktop\Phantasy Star Universe Clementine.lnk"

IF NOT EXIST "%LauncherPath%" (
    ECHO ERROR: SteamTrackedLauncher.bat was not found.
    PAUSE
    EXIT /B 1
)

POWERSHELL -NoProfile -ExecutionPolicy Bypass -Command "$ws = New-Object -ComObject WScript.Shell; $s = $ws.CreateShortcut($env:ShortcutPath); $s.TargetPath = $env:WINDIR + '\System32\cmd.exe'; $s.Arguments = '/c call "' + $env:LauncherPath + '"'; $s.WorkingDirectory = $env:WINDIR + '\System32'; $s.Description = 'Launch Phantasy Star Universe Clementine'; $s.Save()"

IF NOT EXIST "%ShortcutPath%" (
    ECHO WARNING: Desktop shortcut creation failed.
) ELSE (
    ECHO Desktop shortcut created or updated.
)

ECHO.
ECHO ==========================================
ECHO SETUP COMPLETE
ECHO ==========================================
ECHO.
ECHO Desktop shortcut:
ECHO %ShortcutPath%
ECHO.
ECHO Steam Target:
ECHO %WINDIR%\System32\cmd.exe
ECHO.
ECHO Steam Start In:
ECHO %WINDIR%\System32
ECHO.
ECHO Steam Launch Options:
ECHO /c call "%LauncherPath%"
ECHO.
ECHO Add cmd.exe as a Non-Steam Game, then enter the settings above.
ECHO.
PAUSE
EXIT /B 0
