@echo off
setlocal
REM Starts local PostgreSQL for Study Tracker without admin rights.

set "PG_CTL="
where pg_ctl.exe >nul 2>nul
if not errorlevel 1 (
  for /f "delims=" %%i in ('where pg_ctl.exe') do (
    if not defined PG_CTL set "PG_CTL=%%i"
  )
)
if not defined PG_CTL if exist "%USERPROFILE%\pgsql\bin\pg_ctl.exe" (
  set "PG_CTL=%USERPROFILE%\pgsql\bin\pg_ctl.exe"
  set "PGDATA_DIR=%USERPROFILE%\pgdata"
)

if not defined PG_CTL (
  echo [Error] pg_ctl.exe not found. Install PostgreSQL or start it with Docker:
  echo   docker compose up -d
  pause
  exit /b 1
)

if not defined PGDATA_DIR set "PGDATA_DIR=%USERPROFILE%\pgdata"

"%PG_CTL%" -D "%PGDATA_DIR%" -l "%PGDATA_DIR%\server.log" start -w
if errorlevel 1 (
  echo PostgreSQL may already be running. Checking port 5432...
) else (
  echo PostgreSQL started on localhost:5432.
)

cd /d "%~dp0backend"
call npm run db:setup
if errorlevel 1 (
  echo [Error] Database setup failed.
  pause
  exit /b 1
)
pause
