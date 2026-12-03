@echo off
setlocal EnableExtensions EnableDelayedExpansion

set "base=%CD%"
for %%I in ("%base%") do set "projectName=%%~nxI"
if not defined projectName set "projectName=drive_root"
set "defaultOutput=%base%\%projectName%_fileTree_layout.txt"
set "tmpfile=%TEMP%\cutPathV2-%RANDOM%-%RANDOM%.tmp"

rem ============================================================
rem Configuration
rem ============================================================

set "showDates=false"
set "showAbsolutePath=true"

rem true  = do not show completely empty directories
rem false = show completely empty directories as \<empty_dir>
set "skipEmptyDirectories=false"

rem Directory names to skip at any depth
set "skipDirs=scss dist .git node_modules .angular .vscode classes output assets bin"

rem ============================================================
rem Optional command-line flags
rem ============================================================

:parseArgs
if "%~1"=="" goto detectOutput
if /I "%~1"=="--no-header" goto disableHeader
if /I "%~1"=="--no-absolute-path" goto disableHeader
if /I "%~1"=="--help" goto help
if /I "%~1"=="/?" goto help
>&2 echo [ERROR] Unknown argument: "%~1"
endlocal & exit /b 2

:disableHeader
set "showAbsolutePath=false"
shift
goto parseArgs

:help
echo Usage: cutPathV2.bat [--no-header]
echo Default: current-directory-name_fileTree_layout.txt
echo Redirect: cutPathV2.bat ^> output.txt
echo --no-header         Omit the Absolute_Path first line.
echo --no-absolute-path  Alias for --no-header.
endlocal & exit /b 0

rem ============================================================
rem Detect inherited stdout before using any internal redirection.
rem PowerShell exits 10 for console stdout, 11 for redirected stdout.
rem Do not capture it with FOR /F: that would redirect stdout itself.
rem ============================================================

:detectOutput
powershell.exe -NoLogo -NoProfile -NonInteractive -Command "if ([Console]::IsOutputRedirected) { exit 11 } else { exit 10 }"
set "stdoutStatus=%ERRORLEVEL%"
if "%stdoutStatus%"=="10" (
    set "useDefaultOutput=true"
) else if "%stdoutStatus%"=="11" (
    set "useDefaultOutput=false"
) else (
    >&2 echo [ERROR] Could not determine whether stdout is redirected.
    endlocal & exit /b 1
)

> "%tmpfile%" type nul
if errorlevel 1 (
    >&2 echo [ERROR] Could not create temporary listing file.
    endlocal & exit /b 1
)

call :walk "%base%"

if /I "%useDefaultOutput%"=="true" (
    call :writeReport > "%defaultOutput%"
) else (
    call :writeReport
)
set "reportStatus=%ERRORLEVEL%"
del "%tmpfile%" >nul 2>&1

if not "%reportStatus%"=="0" (
    >&2 echo [ERROR] Could not write the tree report.
    endlocal & exit /b 1
)

if /I "%useDefaultOutput%"=="true" (
    >&2 echo [OK] Report saved: "!defaultOutput!"
)
endlocal & exit /b 0

:writeReport
if /I "%showAbsolutePath%"=="true" echo Absolute_Path: !base!
sort "%tmpfile%"
exit /b %ERRORLEVEL%


:walk
set "curr=%~1"

rem ============================================================
rem Write files in current directory
rem ============================================================

for %%f in ("%curr%\*") do (
    if exist "%%~ff" (
        if /I not "%%~af"=="d" if /I not "%%~ff"=="!defaultOutput!" (
            set "full=%%~ff"
            set "rel=!full:%base%\=!"

            if /I "!showDates!"=="true" (
                set "moddate=%%~tf"
                set "created="

                for /f "delims=" %%L in (
                    'dir /a:-d /tc "%%~ff" ^| findstr /R "^[ ]*[0-9]"'
                ) do (
                    set "line=%%L"

                    for /f "tokens=1,2" %%x in ("!line!") do (
                        set "created=%%x %%y"
                    )
                )

                >> "%tmpfile%" echo !created!    !moddate!    !rel!
            ) else (
                >> "%tmpfile%" echo !rel!
            )
        )
    )
)


rem ============================================================
rem Process child directories
rem ============================================================

for /D %%d in ("%curr%\*") do (

    set "skipDir="

    rem --------------------------------------------------------
    rem Skip configured directory names
    rem --------------------------------------------------------

    for %%s in (%skipDirs%) do (
        if /I "%%~nxd"=="%%s" (
            set "skipDir=1"
        )
    )


    rem --------------------------------------------------------
    rem Process directory when it is not explicitly skipped
    rem --------------------------------------------------------

    if not defined skipDir (

        set "directoryHasContent="

        rem Check whether directory contains any file or directory
        for /f "delims=" %%E in (
            'dir /b /a "%%~fd" 2^>nul'
        ) do (
            set "directoryHasContent=1"
        )


        rem ----------------------------------------------------
        rem Completely empty directory
        rem ----------------------------------------------------

        if not defined directoryHasContent (

            if /I "!skipEmptyDirectories!"=="false" (

                set "full=%%~fd"
                set "rel=!full:%base%\=!"

                if /I "!showDates!"=="true" (
                    set "moddate=%%~td"
                    >> "%tmpfile%" echo                 !moddate!    !rel!\^<empty_dir^>
                ) else (
                    >> "%tmpfile%" echo !rel!\^<empty_dir^>
                )
            )

        ) else (

            rem ------------------------------------------------
            rem Non-empty directory: recurse normally
            rem ------------------------------------------------

            call :walk "%%~fd"
        )
    )
)

exit /b
