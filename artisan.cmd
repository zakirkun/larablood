@echo off
setlocal
pushd "%~dp0" || exit /b 1
if not defined BLOOD_CC if exist D:\tools\LLVM\bin\clang.exe set "PATH=D:\tools\LLVM\bin;%PATH%"
if not defined LIB (
  for /f "usebackq tokens=*" %%i in (`"%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do call "%%i\VC\Auxiliary\Build\vcvars64.bat" >nul
)
blood run app.main -- %*
set "status=%errorlevel%"
popd
exit /b %status%
