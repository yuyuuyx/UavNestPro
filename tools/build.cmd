@echo off
setlocal

rem Locate DevEco Studio: DEVECO_STUDIO_HOME first, then common install paths.
if not defined DEVECO_STUDIO_HOME if exist "D:\DevEco Studio\tools\hvigor\bin\hvigorw.bat" set "DEVECO_STUDIO_HOME=D:\DevEco Studio"
if not defined DEVECO_STUDIO_HOME if exist "E:\DevEco Studio\tools\hvigor\bin\hvigorw.bat" set "DEVECO_STUDIO_HOME=E:\DevEco Studio"
if not defined DEVECO_STUDIO_HOME if exist "F:\DevEco Studio\tools\hvigor\bin\hvigorw.bat" set "DEVECO_STUDIO_HOME=F:\DevEco Studio"
if not defined DEVECO_STUDIO_HOME if exist "C:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.bat" set "DEVECO_STUDIO_HOME=C:\Program Files\Huawei\DevEco Studio"
if not defined DEVECO_STUDIO_HOME (
  echo [build] DevEco Studio not found, set DEVECO_STUDIO_HOME and retry.
  exit /b 1
)

set "DEVECO_SDK_HOME=%DEVECO_STUDIO_HOME%\sdk"
set "NODE_HOME=%DEVECO_STUDIO_HOME%\tools\node"
set "JAVA_HOME=%DEVECO_STUDIO_HOME%\jbr"
set "PATH=%NODE_HOME%;%DEVECO_STUDIO_HOME%\tools\ohpm\bin;%DEVECO_STUDIO_HOME%\tools\hvigor\bin;%PATH%"
cd /d "%~dp0.."

echo [build] DevEco Studio: %DEVECO_STUDIO_HOME%

rem Install ohpm dependencies, including the AMap map SDK.
call "%DEVECO_STUDIO_HOME%\tools\ohpm\bin\ohpm.bat" install
if errorlevel 1 exit /b %ERRORLEVEL%

call "%DEVECO_STUDIO_HOME%\tools\hvigor\bin\hvigorw.bat" --mode module -p product=default -p buildMode=debug assembleHap --no-daemon
exit /b %ERRORLEVEL%
