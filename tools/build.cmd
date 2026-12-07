@echo off
setlocal
set "DEVECO_SDK_HOME=D:\DevEco Studio\sdk"
set "NODE_HOME=D:\DevEco Studio\tools\node"
set "JAVA_HOME=D:\DevEco Studio\jbr"
set "HVIGOR_USER_HOME=D:\workspace\harness 2\uav-nest-login\.hvigor-home"
set "npm_config_cache=D:\workspace\harness 2\uav-nest-login\.npm-cache"
set "PATH=D:\DevEco Studio\tools\node;%PATH%"
cd /d "%~dp0.."
call "D:\DevEco Studio\tools\hvigor\bin\hvigorw.bat" --mode module -p product=default -p buildMode=debug assembleHap --no-daemon
exit /b %ERRORLEVEL%