@echo off
setlocal EnableExtensions EnableDelayedExpansion

title Race Backup (up to 3 targets; stop when first finishes)

echo ========= RACE BACKUP =========
echo This will copy ONE source folder to up to THREE destinations in parallel.
echo As soon as one job FINISHES successfully, the others will be stopped.
echo.

:: --- Ask for SOURCE ---
set "SRC="
set /p SRC=Enter SOURCE folder (e.g. C:\Users\Me\Documents): 
if "%SRC%"=="" (echo No source provided. Exiting.& pause & exit /b)
if not exist "%SRC%" (echo Source does not exist: "%SRC%"& pause & exit /b)

:: --- Ask for DESTINATIONS (up to 3, blanks allowed) ---
echo.
echo Enter up to 3 DESTINATION folders (blank to skip a slot).
set "DST1="
set "DST2="
set "DST3="
set /p DST1=Destination #1 (e.g. D:\Backup1): 
set /p DST2=Destination #2 (optional): 
set /p DST3=Destination #3 (optional): 

if "%DST1%"=="" if "%DST2%"=="" if "%DST3%"=="" (
  echo No destinations provided. Exiting.
  pause & exit /b
)

:: --- Timestamp subfolder to avoid collisions ---
for /f "tokens=1-4 delims=/- " %%a in ("%date%") do set "DS=%%a-%%b-%%c"
set "TS=%time: =0%"
set "TS=%TS::=%"
set "TS=%TS:.=%"
set "STAMP=%DS%_%TS%"

:: --- Temp markers ---
set "MARK1=%TEMP%\raceb_job1.done"
set "MARK2=%TEMP%\raceb_job2.done"
set "MARK3=%TEMP%\raceb_job3.done"
set "FAIL1=%TEMP%\raceb_job1.fail"
set "FAIL2=%TEMP%\raceb_job2.fail"
set "FAIL3=%TEMP%\raceb_job3.fail"
del /q "%MARK1%" "%MARK2%" "%MARK3%" "%FAIL1%" "%FAIL2%" "%FAIL3%" 2>nul

:: --- Logging ---
set "LOGDIR=%TEMP%\race_backup_logs_%STAMP%"
mkdir "%LOGDIR%" >nul 2>&1

echo.
echo Launching jobs...
set "JOBCOUNT=0"

:: Function-like launcher via CALL
:: %1 = dest, %2 = jobid (1..3)
:maybe_launch
rem (placeholder)

:: --- JOB 1 ---
if not "%DST1%"=="" (
  set /a JOBCOUNT+=1
  mkdir "%DST1%\RaceBackup_%STAMP%" >nul 2>&1
  start "RACEB-1" /b cmd /c ^
  "robocopy ""%SRC%"" ""%DST1%\RaceBackup_%STAMP%"" /E /COPY:DAT /R:1 /W:1 /MT:16 /NFL /NDL /NP /NJH /NJS ^
   /XD ""$RECYCLE.BIN"" ""System Volume Information"" ^
   /LOG:""%LOGDIR%\job1.log"" & ^
   if errorlevel 8 (echo FAIL>""%FAIL1%"") else (echo JOB1>""%MARK1%"")"
  echo  - Job1 -> "%DST1%\RaceBackup_%STAMP%" (window: RACEB-1)
)

:: --- JOB 2 ---
if not "%DST2%"=="" (
  set /a JOBCOUNT+=1
  mkdir "%DST2%\RaceBackup_%STAMP%" >nul 2>&1
  start "RACEB-2" /b cmd /c ^
  "robocopy ""%SRC%"" ""%DST2%\RaceBackup_%STAMP%"" /E /COPY:DAT /R:1 /W:1 /MT:16 /NFL /NDL /NP /NJH /NJS ^
   /XD ""$RECYCLE.BIN"" ""System Volume Information"" ^
   /LOG:""%LOGDIR%\job2.log"" & ^
   if errorlevel 8 (echo FAIL>""%FAIL2%"") else (echo JOB2>""%MARK2%"")"
  echo  - Job2 -> "%DST2%\RaceBackup_%STAMP%" (window: RACEB-2)
)

:: --- JOB 3 ---
if not "%DST3%"=="" (
  set /a JOBCOUNT+=1
  mkdir "%DST3%\RaceBackup_%STAMP%" >nul 2>&1
  start "RACEB-3" /b cmd /c ^
  "robocopy ""%SRC%"" ""%DST3%\RaceBackup_%STAMP%"" /E /COPY:DAT /R:1 /W:1 /MT:16 /NFL /NDL /NP /NJH /NJS ^
   /XD ""$RECYCLE.BIN"" ""System Volume Information"" ^
   /LOG:""%LOGDIR%\job3.log"" & ^
   if errorlevel 8 (echo FAIL>""%FAIL3%"") else (echo JOB3>""%MARK3%"")"
  echo  - Job3 -> "%DST3%\RaceBackup_%STAMP%" (window: RACEB-3)
)

if %JOBCOUNT% EQU 0 (
  echo No valid jobs to run. Exiting.
  pause & exit /b
)

echo.
echo Waiting for the FIRST job to finish...

:: --- Poll for completion or total failure ---
set "WINNER="
:poll
if exist "%MARK1%" set "WINNER=JOB1"
if exist "%MARK2%" if not defined WINNER set "WINNER=JOB2"
if exist "%MARK3%" if not defined WINNER set "WINNER=JOB3"

:: If all defined jobs failed (fail markers exist and no winner), abort.
set "FAILCOUNT=0"
if exist "%FAIL1%" set /a FAILCOUNT+=1
if exist "%FAIL2%" set /a FAILCOUNT+=1
if exist "%FAIL3%" set /a FAILCOUNT+=1

if defined WINNER goto stop_others
if %FAILCOUNT% GEQ %JOBCOUNT% goto all_failed

:: sleep ~1s
ping -n 2 127.0.0.1 >nul
goto poll

:stop_others
echo.
echo === Winner detected: %WINNER% ===
echo Stopping remaining robocopy jobs...
:: Brutal but effective: kill all robocopy processes
taskkill /im robocopy.exe /f >nul 2>&1

echo.
echo Logs are in: %LOGDIR%
echo Winner job: %WINNER%
echo.
echo Done. You can verify the completed destination and keep or delete the others.
pause
exit /b 0

:all_failed
echo.
echo All started jobs reported FAILURE (robocopy errorlevel >= 8).
echo Check logs in: %LOGDIR%
type "%LOGDIR%\job1.log" 2>nul | more
echo.
pause
exit /b 1
