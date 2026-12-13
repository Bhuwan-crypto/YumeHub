@echo off
setlocal
cd /d "%~dp0"
set "SDK=%USERPROFILE%\develop\flutter"
if exist "%SDK%\bin\flutter.bat" set "PATH=%SDK%\bin;%PATH%"
where flutter >nul 2>&1 && goto ready
where git >nul 2>&1 || goto failed
echo Downloading the official stable Flutter SDK with Dart...
git clone --depth 1 --branch stable https://github.com/flutter/flutter.git "%SDK%" || goto failed
set "PATH=%SDK%\bin;%PATH%"
:ready
where code >nul 2>&1 && call code --install-extension Dart-Code.flutter
if exist "%SDK%\bin\flutter.bat" if not exist ".vscode\settings.json" echo {"dart.flutterSdkPath":"%SDK:\=/%"}> ".vscode\settings.json"
call flutter --version || goto failed
if exist web\index.html if exist android\app goto packages
set "SCAFFOLD=%TEMP%\first_app_%RANDOM%_%RANDOM%"
if exist "%SCAFFOLD%" goto failed
call flutter create --no-pub --project-name first_app --platforms=android,web "%SCAFFOLD%" || goto failed
for %%D in (android web) do (
  if not exist "%%D" (
    xcopy "%SCAFFOLD%\%%D" "%%D\" /E /I /H /Y >nul || goto failed
  )
)
if not exist .metadata copy "%SCAFFOLD%\.metadata" .metadata >nul
:packages
call flutter pub get || goto failed
call flutter test || goto failed
call flutter run -d edge
pause
exit /b
:failed
echo Setup stopped. Check the error above and your internet connection.
pause
exit /b 1
