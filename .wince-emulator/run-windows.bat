@echo off
setlocal
set "ROOT=%~dp0"
if not exist "%ROOT%bin\DeviceEmulator.exe" (
  echo Emulator workspace is not prepared. Run prepare.sh first. 1>&2
  exit /b 1
)
if not exist "%ROOT%state" mkdir "%ROOT%state"
if not exist "%ROOT%share\Installers" mkdir "%ROOT%share\Installers"

rem Fixed QVGA skin keeps stylus coordinates aligned for CAB installation.
set "VIDEO_ARGS=/skin "%ROOT%images\pocket_pc_pe_emulator.xml""

:parse_args
if /I "%~1"=="/resizable" (
  set "VIDEO_ARGS=/video 240x320x16"
  shift
  goto parse_args
)

if "%~1"=="" goto stage_default
goto stage_installer

:stage_default
if exist "%ROOT%..\release\windows-mobile-arm.cab" (
  copy /Y "%ROOT%..\release\windows-mobile-arm.cab" "%ROOT%share\Installers\" >nul
  echo Staged installer: windows-mobile-arm.cab
)
goto launch

:stage_installer
if "%~1"=="" goto launch
if not exist "%~1" (
  echo Installer not found: %~1 1>&2
  exit /b 1
)
copy /Y "%~1" "%ROOT%share\Installers\" >nul
echo Staged installer: %~nx1
shift
goto stage_installer

:launch
"%ROOT%bin\DeviceEmulator.exe" "%ROOT%images\PPC_USA.BIN" /memsize 128 %VIDEO_ARGS% /vmname "Windows Mobile 6 Professional" /sharedfolder "%ROOT%share" /nosecurityprompt /vmid {6f4f8f7a-1ba2-4c1d-9a37-3c0f2e6aa101} /s "%ROOT%state\PPC_USA.dess"
