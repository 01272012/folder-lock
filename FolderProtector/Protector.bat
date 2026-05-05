@echo off
setlocal enabledelayedexpansion
color 0a
title Ultimate Persistent Protector

:: --- SHARED SETTINGS ---
set "log_file=%~dp0locked_folders.txt"
set "intruder_log=%~dp0intruder_log.txt"
set "timer_file=%~dp0lock_timer.txt"
set "pass_file=%~dp0secret.key"
set "pin_file=%~dp0master.pin"
set "lockout_file=%~dp0lockout.tmp"
set "watchdog=%temp%\fp_watchdog.bat"
set "reg_key=HKCU\Software\Microsoft\Windows\CurrentVersion\Run"

:: --- STARTUP PERSISTENCE ---
reg add %reg_key% /v "FolderProtector" /t REG_SZ /d "\"%~f0\"" /f >nul 2>&1

:: --- WATCHDOG CREATION ---
(
echo :LOOP
echo tasklist /FI "WINDOWTITLE eq Ultimate Persistent Protector" ^| find /i "cmd.exe" ^>nul
echo if %%errorlevel%% neq 0 start "" "%~f0"
echo timeout /t 2 /nobreak ^>nul
echo goto LOOP
) > "%watchdog%"

:: Launch the ghost hidden
if "%1" neq "watchdog" start /min cmd /c "%watchdog%" watchdog

:: --- STEALTH LOCKOUT CHECK ---
if exist "%lockout_file%" (
    set /p lock_time=<"%lockout_file%"
    for /f %%i in ('powershell -command "[int][datetimeoffset]::Now.ToUnixTimeSeconds()"') do set "now=%%i"
    if !now! LSS !lock_time! exit
    del "%lockout_file%"
)

:: --- FIRST RUN SETUP ---
if not exist "%pin_file%" (
    cls
    echo [FIRST RUN SETUP]
    set /p "newpin=Set 4-digit Master PIN: "
    echo !newpin! > "%pin_file%"
    attrib +h +s "%pin_file%"
    cls & goto START
)

:: Reboot Check
if exist "%timer_file%" (
    for /f "skip=1 delims=" %%a in (%timer_file%) do set "fpath=%%a"
    goto MONITOR
)

:START
cls
echo 1. Protect a Folder
echo 2. View History
echo 3. Unlock/Access Folder
echo 4. View Intruder Log
echo 5. Check Remaining Time
echo 6. MASTER RESET
echo 7. Exit (PIN Required + Stop Watchdog)
set /p choice="Selection: "

if "%choice%"=="1" goto FOLDER_MENU
if "%choice%"=="2" goto VIEW_LOG
if "%choice%"=="3" goto UNLOCK_PICKER
if "%choice%"=="4" goto VIEW_INTRUDERS
if "%choice%"=="5" goto SECURE_TIME_CHECK
if "%choice%"=="6" goto MASTER_RESET
if "%choice%"=="7" goto PIN_EXIT
goto START

:PIN_EXIT
cls
set /p checkpin="Enter PIN to Close: "
attrib -h -s "%pin_file%"
set /p realpin=<"%pin_file%"
attrib +h +s "%pin_file%"
if "%checkpin%"=="%realpin%" (
    taskkill /FI "WINDOWTITLE eq cmd /c %watchdog% watchdog" /F >nul 2>&1
    del "%watchdog%"
    reg delete %reg_key% /v "FolderProtector" /f >nul 2>&1
    exit
) else (
    echo Incorrect PIN. Access Denied.
    pause & goto START
)

:MONITOR
cls
9>>"%~f0" (
    if not exist "%timer_file%" goto START
    set /p target_ts=<"%timer_file%"
    echo PROTECTION ACTIVE.
    :TIME_LOOP
    for /f %%i in ('powershell -command "[int][datetimeoffset]::Now.ToUnixTimeSeconds()"') do set "now=%%i"
    if !now! LSS !target_ts! (
        for %%I in ("%fpath%") do set "fname=%%~nxI"
        taskkill /FI "WINDOWTITLE eq !fname!" /IM explorer.exe /F >nul 2>&1
        timeout /t 2 >nul
        goto TIME_LOOP
    )
    del "%timer_file%" & attrib -h -s "%pass_file%" & del "%pass_file%"
    echo Lock Expired! & pause & goto START
)

:MASTER_RESET
cls
set /p checkpin="Enter Master PIN for Reset: "
attrib -h -s "%pin_file%"
set /p realpin=<"%pin_file%"
attrib +h +s "%pin_file%"
if "%checkpin%"=="%realpin%" (
    taskkill /FI "WINDOWTITLE eq cmd /c %watchdog% watchdog" /F >nul 2>&1
    del "%watchdog%"
    reg delete %reg_key% /v "FolderProtector" /f >nul 2>&1
    if exist "%log_file%" del "%log_file%"
    if exist "%timer_file%" del "%timer_file%"
    attrib -h -s "%intruder_log%" 2>nul & if exist "%intruder_log%" del "%intruder_log%"
    attrib -h -s "%pass_file%" 2>nul & if exist "%pass_file%" del "%pass_file%"
    echo System Wiped. & pause & goto START
) else (echo Denied. & pause & goto START)

:FOLDER_MENU
cls
echo 1. Documents  2. Desktop  3. Downloads  4. Custom
set /p fchoice="Selection: "
if "%fchoice%"=="1" set "fpath=%userprofile%\Documents"
if "%fchoice%"=="2" set "fpath=%userprofile%\Desktop"
if "%fchoice%"=="3" set "fpath=%userprofile%\Downloads"
if "%fchoice%"=="4" set /p fpath="Type full path: "
findstr /X /C:"%fpath%" "%log_file%" >nul 2>&1
if %errorlevel% neq 0 echo %fpath% >> "%log_file%"

:DUR_MENU
cls
echo Choose Duration:
echo 1. 10m  2. 1h  3. 24h
set /p dchoice="Selection: "
if %dchoice%==1 set /a dur=600
if %dchoice%==2 set /a dur=3600
if %dchoice%==3 set /a dur=86400

for /f %%i in ('powershell -command "[int]([datetimeoffset]::Now.ToUnixTimeSeconds() + %dur%)"') do set "unlock_ts=%%i"
(echo %unlock_ts% & echo %fpath%) > "%timer_file%"
set /p pass="Set Password: "
echo %pass% > "%pass_file%"
attrib +h +s "%pass_file%"
goto MONITOR

:SECURE_TIME_CHECK
cls
if not exist "%pass_file%" (echo No active password. & pause & goto START)
set /p real_pass=<"%pass_file%"
set /p checkpass="Enter Password: "
if "%checkpass%"=="%real_pass%" (
    set /p target_ts=<"%timer_file%"
    for /f "delims=" %%i in ('powershell -command "$diff = [datetimeoffset]::FromUnixTimeSeconds(%target_ts%) - [datetimeoffset]::Now; \"$([int]$diff.TotalHours)h $($diff.Minutes)m left\""') do set "remains=%%i"
    echo Time remaining: %remains%
) else (echo Denied.)
pause & goto START

:UNLOCK_PICKER
cls
if not exist "%pass_file%" (echo No password set. & pause & goto START)
set /p real_pass=<"%pass_file%"
set /p checkpass="Enter Password: "
if "%checkpass%"=="%real_pass%" (start "" "%fpath%") else (echo Denied.)
pause & goto START

:VIEW_LOG
cls & type "%log_file%" & pause & goto START

:VIEW_INTRUDERS
cls
attrib -h -s "%intruder_log%" 2>nul
if exist "%intruder_log%" (type "%intruder_log%" & attrib +h +s "%intruder_log%") else (echo No logs.)
pause & goto START
