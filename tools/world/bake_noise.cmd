@echo off
setlocal
pushd "%~dp0..\..\.godot\worldlab" || exit /b 1
for /f "usebackq tokens=*" %%P in (`"%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do set "VS=%%P"
if not defined VS exit /b 1
call "%VS%\VC\Auxiliary\Build\vcvars64.bat" || exit /b 1
cl /nologo /std:c++20 /EHsc /O2 /fp:precise /MT /Iwicked\WickedEngine "%~dp0strata.cpp" /Fe:strata.exe || exit /b 1
strata.exe || exit /b 1
popd
