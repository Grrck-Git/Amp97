@echo off
setlocal
pushd "%~dp0" || exit /b 1
set "PY=runtime\python.exe"
if exist "%PY%" goto launch
set "PY=.venv\Scripts\python.exe"
if not exist "%PY%" py -3.12 -m venv .venv
if not exist "%PY%" goto failed
"%PY%" -m pip install -r requirements.txt || goto failed
:launch
"%PY%" amp97.py %*
if errorlevel 1 goto failed
popd
exit /b 0
:failed
echo Amp97 could not start. Check the error above.
pause
popd
exit /b 1
