@echo off
setlocal
pushd "%~dp0" || exit /b 1
if not exist "amp97.py" goto extract
if not exist "media.py" goto extract
set "PY=runtime\python.exe"
if exist "%PY%" goto launch
set "PY=.venv\Scripts\python.exe"
if exist "%PY%" goto install
for %%V in (3.12 3.11 3.10) do (
    py -%%V -c "import sys; sys.exit(sys.maxsize <= 2**32)" >nul 2>&1
    if not errorlevel 1 (
        py -%%V -m venv .venv || goto failed
        goto install
    )
)
echo No bundled runtime or compatible 64-bit Python 3.10-3.12 found.
goto extract
:install
"%PY%" -m pip --version >nul 2>&1
if not errorlevel 1 goto dependencies
echo Restoring pip inside Amp97's virtual environment...
"%PY%" -m ensurepip --upgrade --default-pip || goto repairfailed
"%PY%" -m pip --version || goto repairfailed
:dependencies
echo Setting up Amp97 dependencies...
"%PY%" -m pip install -r requirements.txt || goto failed
:launch
if /i "%~1"=="--debug" goto console
for %%I in ("%PY%") do set "GUI=%%~dpIpythonw.exe"
if not exist "%GUI%" goto console
start "" "%GUI%" "%CD%\amp97.py" %*
if errorlevel 1 goto failed
popd
exit /b 0
:console
"%PY%" amp97.py %*
if errorlevel 1 goto failed
popd
exit /b 0
:repairfailed
echo Extract Amp97 to a fresh folder and run Amp97.cmd there.
goto failed
:extract
echo Use Extract All on the complete ZIP before running Amp97.cmd.
:failed
echo Amp97 could not start. Check the error above.
pause
popd
exit /b 1
