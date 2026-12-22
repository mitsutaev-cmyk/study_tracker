@echo off
setlocal

echo === Build Study Tracker (Windows EXE) ===
echo.

where flutter >nul 2>nul
if errorlevel 1 (
  echo [Error] Flutter was not found in PATH.
  echo Install Flutter: https://docs.flutter.dev/get-started/install/windows
  exit /b 1
)

call flutter config --enable-windows-desktop >nul
call flutter pub get
if errorlevel 1 exit /b 1

call flutter build windows --release
if errorlevel 1 (
  echo.
  echo [Error] Build failed.
  echo Windows desktop build requires Visual Studio with the
  echo "Desktop development with C++" workload installed.
  echo After installing it, run: flutter doctor
  exit /b 1
)

echo.
echo Done. EXE file:
echo %~dp0build\windows\x64\runner\Release\flutter_app.exe
echo.
echo Run it by double-click. To move to another PC, copy the whole
echo Release folder (not only the exe).
pause
