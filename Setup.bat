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
GOTO ADD_TO_STEAM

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

:ADD_TO_STEAM
SET "LauncherPath=%~dp0SteamTrackedLauncher.bat"

IF NOT EXIST "%LauncherPath%" (
    ECHO ERROR: SteamTrackedLauncher.bat was not found.
    PAUSE
    EXIT /B 1
)

ECHO.
ECHO Adding Phantasy Star Universe Clementine to Steam...

IF NOT EXIST "%~dp0AddToSteam.ps1" (
    ECHO ERROR: AddToSteam.ps1 was not found.
    ECHO Steam registration was NOT completed.
    SET "SteamSetupResult=missing"
) ELSE (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0AddToSteam.ps1"
    IF ERRORLEVEL 1 (
        ECHO ERROR: Steam registration failed. See the message above.
        SET "SteamSetupResult=failed"
    ) ELSE (
        ECHO Steam registration completed and verified successfully.
        SET "SteamSetupResult=success"
    )
)

ECHO.
ECHO ==========================================
ECHO SETUP COMPLETE
ECHO ==========================================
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
PAUSE
IF /I NOT "%SteamSetupResult%"=="success" EXIT /B 1
EXIT /B 0
