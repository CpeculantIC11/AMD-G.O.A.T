@echo off
setlocal DisableDelayedExpansion
cd /d "%~dp0bin" || exit /b 1
if not defined MODELS_DIR set "MODELS_DIR=%~dp0models"
if not defined PORT set "PORT=8080"
set "ORIG=%MODELS_DIR%/luce/LuceQwen4-35B-Fast-UD-Q4_K_XL-00001-of-00002.gguf"
set "HOT=%MODELS_DIR%/luce-hot/LuceQwen4-35B-Fast-Hot80s2-UD-Q4_K_XL-00001-of-00002.gguf"
set "MMPROJ=%MODELS_DIR%/qwen4/mmproj-Qwen4-35B-A3B-Q8_0.gguf"
if not exist "%MMPROJ%" goto missing
if exist "%HOT%" goto run
if not exist "%ORIG%" goto missing
if not exist "%ORIG:00001-of=00002-of%" goto missing
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Prepare-Model.ps1" -Source "%ORIG%" -Target "%HOT%"
if errorlevel 1 goto failed
:run
rem GOAT_ORDINARY=1 skips the fast mode of the card.
set "GOAT_MODE="
if "%GOAT_ORDINARY%"=="1" set "GOAT_MODE=-Ordinary"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-Server.ps1" -Mode Rewrite -Model "%HOT%" -Projector "%MMPROJ%" -Port %PORT% %GOAT_MODE%
if not "%errorlevel%"=="0" pause
exit /b
:missing
echo Missing model files. See README.txt.
pause
exit /b 1
:failed
echo The model was not prepared. See the message above.
pause
exit /b 1
