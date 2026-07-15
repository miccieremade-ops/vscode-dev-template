@echo off
setlocal EnableExtensions DisableDelayedExpansion

rem Environment settings:
set "WINDOWS_DRIVE=D:"
set "WSL_WINDOWS_DRIVE=/mnt/d"

rem Usage:
rem   create-project_v5.bat project-A
rem   create-project_v5.bat project-A Ubuntu

if "%~1"=="" (
    echo Usage: %~nx0 PROJECT_NAME [WSL_DISTRO]
    exit /b 1
)

set "PROJECT=%~1"
set "DISTRO=%~2"

rem Limit project names to characters that are safe in CMD, PowerShell, and Bash.
powershell.exe -NoProfile -Command "if ($env:PROJECT -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$') { exit 1 }"
if errorlevel 1 (
    echo ERROR: PROJECT_NAME may contain only letters, numbers, dot, underscore, and hyphen.
    exit /b 1
)

set "DOCS_PROJECT=%WINDOWS_DRIVE%\docs\projects\%PROJECT%"
set "SHARED_PROJECT=%WINDOWS_DRIVE%\projects\%PROJECT%"
set "DOCS_LINK=%DOCS_PROJECT%\dev"

rem 1. The Obsidian project folder must already exist.
if not exist "%DOCS_PROJECT%\" (
    echo ERROR: "%DOCS_PROJECT%" does not exist.
    exit /b 1
)

rem 2. Create missing Windows shared folders.
if not exist "%SHARED_PROJECT%\context\" (
    mkdir "%SHARED_PROJECT%\context"
    if errorlevel 1 (
        echo ERROR: Failed to create "%SHARED_PROJECT%\context".
        exit /b 1
    )
)

if not exist "%SHARED_PROJECT%\design\" (
    mkdir "%SHARED_PROJECT%\design"
    if errorlevel 1 (
        echo ERROR: Failed to create "%SHARED_PROJECT%\design".
        exit /b 1
    )
)

if not exist "%SHARED_PROJECT%\operations\review\" (
    mkdir "%SHARED_PROJECT%\operations\review"
    if errorlevel 1 (
        echo ERROR: Failed to create "%SHARED_PROJECT%\operations\review".
        exit /b 1
    )
)

rem 3. Create or validate the Obsidian Junction:
rem    D:\docs\projects\PROJECT\dev -> D:\projects\PROJECT
if exist "%DOCS_LINK%\" (
    powershell.exe -NoProfile -Command "$p = Get-Item -LiteralPath $env:DOCS_LINK -Force; $expected = [IO.Path]::GetFullPath($env:SHARED_PROJECT).TrimEnd('\'); $targets = @($p.Target | ForEach-Object { [IO.Path]::GetFullPath($_).TrimEnd('\') }); if ($p.LinkType -ne 'Junction' -or $targets -notcontains $expected) { exit 1 }"
    if errorlevel 1 (
        echo ERROR: "%DOCS_LINK%" exists but is not the expected Junction.
        exit /b 1
    )
) else (
    if exist "%DOCS_LINK%" (
        echo ERROR: "%DOCS_LINK%" exists but is not a directory Junction.
        exit /b 1
    )
    mklink /J "%DOCS_LINK%" "%SHARED_PROJECT%" >nul
    if errorlevel 1 (
        echo ERROR: Failed to create Junction "%DOCS_LINK%".
        exit /b 1
    )
)

rem 4. Create the WSL project folders.
set "WSL_ARGS="
if not "%DISTRO%"=="" set "WSL_ARGS=-d "%DISTRO%""

wsl.exe %WSL_ARGS% -- bash -lc "mkdir -p ~/projects/%PROJECT%/src"
if errorlevel 1 (
    echo ERROR: Failed to create ~/projects/%PROJECT%/src.
    exit /b 1
)

wsl.exe %WSL_ARGS% -- bash -lc "mkdir -p ~/projects/%PROJECT%/tests"
if errorlevel 1 (
    echo ERROR: Failed to create ~/projects/%PROJECT%/tests.
    exit /b 1
)

wsl.exe %WSL_ARGS% -- bash -lc "mkdir -p ~/projects/%PROJECT%/scripts"
if errorlevel 1 (
    echo ERROR: Failed to create ~/projects/%PROJECT%/scripts.
    exit /b 1
)

wsl.exe %WSL_ARGS% -- bash -lc "mkdir -p ~/projects/%PROJECT%/config"
if errorlevel 1 (
    echo ERROR: Failed to create ~/projects/%PROJECT%/config.
    exit /b 1
)

wsl.exe %WSL_ARGS% -- bash -lc "mkdir -p ~/projects/%PROJECT%/data"
if errorlevel 1 (
    echo ERROR: Failed to create ~/projects/%PROJECT%/data.
    exit /b 1
)

wsl.exe %WSL_ARGS% -- bash -lc "mkdir -p ~/projects/%PROJECT%/logs"
if errorlevel 1 (
    echo ERROR: Failed to create ~/projects/%PROJECT%/logs.
    exit /b 1
)

wsl.exe %WSL_ARGS% -- bash -lc "mkdir -p ~/projects/%PROJECT%/.devcontainer"
if errorlevel 1 (
    echo ERROR: Failed to create ~/projects/%PROJECT%/.devcontainer.
    exit /b 1
)

rem 5. Create or replace the WSL docs symbolic link.
wsl.exe %WSL_ARGS% -- bash -lc "ln -sfnT %WSL_WINDOWS_DRIVE%/projects/%PROJECT% ~/projects/%PROJECT%/docs"
if errorlevel 1 (
    echo ERROR: Failed to create the WSL docs symbolic link.
    exit /b 1
)

echo.
echo Completed: %PROJECT%
echo Windows shared : %SHARED_PROJECT%
echo Obsidian link  : %DOCS_LINK%
echo WSL project    : ~/projects/%PROJECT%
echo WSL docs link  : ~/projects/%PROJECT%/docs -^> %WSL_WINDOWS_DRIVE%/projects/%PROJECT%
exit /b 0
