@echo off
rem Usage: upload_clips.bat 192.168.43.57   (the IP the glasses print on the Serial Monitor)
if "%1"=="" (echo Usage: upload_clips.bat GLASSES_IP & exit /b 1)
for %%f in (clips\*.wav) do curl --data-binary "@%%f" "http://%1/clip?id=%%~nf"
