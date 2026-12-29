@echo off
rem Builds Me163FM.dll with the Visual Studio C++ Build Tools, and five test programs.
rem Eagle Dynamics' header wHumanCustomPhysicsAPI.h is taken from your own DCS folder. Installed elsewhere? Set DCS_DIR first.
setlocal
cd /d "%~dp0"
if not defined DCS_DIR set "DCS_DIR=C:\Program Files\Eagle Dynamics\DCS World"
if not exist "%DCS_DIR%\API\include\FM\wHumanCustomPhysicsAPI.h" (echo DCS header not found, set DCS_DIR & exit /b 1)
for /f "usebackq delims=" %%i in (`"%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe" -products * -latest -property installationPath`) do set "VS=%%i"
if not defined VS (echo Visual Studio Build Tools not found & exit /b 1)
call "%VS%\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1
if not exist build mkdir build
set "OPT=/nologo /std:c++17 /O2 /W3 /EHsc /MT /D_CRT_SECURE_NO_WARNINGS"
cl %OPT% /I "%DCS_DIR%\API\include\FM" /LD src\me163_dcs.cpp /Fo:build\ /Fe:build\Me163FM.dll || exit /b 1
cl %OPT% /I "%DCS_DIR%\API\include\FM" test\fake_dcs.cpp /Fo:build\ /Fe:build\fake_dcs.exe || exit /b 1
cl %OPT% /LD test\fake_cockpit.cpp /Fo:build\ /Fe:build\CockpitBase.dll || exit /b 1
cl %OPT% test\failures.cpp /Fo:build\ /Fe:build\failures.exe || exit /b 1
cl %OPT% /I src test\wingdrop.cpp /Fo:build\ /Fe:build\wingdrop.exe || exit /b 1
cl %OPT% /I src test\drag\chart.cpp /Fo:build\ /Fe:build\chart.exe || exit /b 1
