@ECHO OFF
TITLE Phantasy Star Universe Clementine

IF NOT EXIST "%~dp0config.bat" (
    ECHO Configuration missing.
    ECHO Please run Setup.bat first.
    PAUSE
    EXIT /B 1
)

CALL "%~dp0config.bat"

IF NOT EXIST "%GameExecutable%" (
    ECHO ERROR: Clementine launcher was not found:
    ECHO %GameExecutable%
    ECHO.
    ECHO Please rerun Setup.bat to update your configuration.
    PAUSE
    EXIT /B 1
)

IF NOT EXIST "%GameWorkingDirectory%\" (
    ECHO ERROR: Game installation folder was not found:
    ECHO %GameWorkingDirectory%
    ECHO.
    ECHO Please rerun Setup.bat.
    PAUSE
    EXIT /B 1
)

CD /D "%GameWorkingDirectory%"

ECHO Starting %GameName%...
ECHO.

START "" "%GameExecutable%"

ECHO Waiting for PSU to start...

:WAIT_GAME
TASKLIST /FI "IMAGENAME eq %GameProcess%" 2>NUL | FIND /I "%GameProcess%" >NUL
IF ERRORLEVEL 1 (
    CHOICE /C YN /N /T 2 /D Y >NUL
    GOTO WAIT_GAME
)

ECHO.
ECHO PSU is running. Steam tracking active.
ECHO.

:CHECK_GAME
TASKLIST /FI "IMAGENAME eq %GameProcess%" 2>NUL | FIND /I "%GameProcess%" >NUL
IF NOT ERRORLEVEL 1 (
    CHOICE /C YN /N /T 3 /D Y >NUL
    GOTO CHECK_GAME
)

ECHO.
ECHO PSU has closed.
ECHO Closing Steam tracking session...
EXIT /B 0
