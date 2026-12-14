@echo off
setlocal
cd /d "%~dp0.."
if not exist .godot\search mkdir .godot\search
pushd .godot\search
set "GODOT=%~1"
if not defined GODOT set "GODOT=Godot_v4.7.2-stable_win64_console.exe"
"%GODOT%" --headless --audio-driver Dummy --dump-gdextension-interface || exit /b 1
for /f "usebackq tokens=*" %%P in (`"%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do set "VS=%%P"
if not defined VS exit /b 1
call "%VS%\VC\Auxiliary\Build\vcvars64.bat" || exit /b 1
cl /nologo /std:c++17 /EHsc /O2 /fp:precise /MT /LD /I. ..\..\native\search.cpp /link /OUT:search.dll || exit /b 1
copy /y search.dll ..\..\native\search.dll
popd
