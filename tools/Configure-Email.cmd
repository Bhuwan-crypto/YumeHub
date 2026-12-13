@echo off
setlocal
cd /d "%~dp0.." || exit /b 1
set "ref=dvokasvpjihptiwgkrvu"
set "stage=%TEMP%\YumeHub-links-%RANDOM%-%RANDOM%"
if exist "%stage%" exit /b 1
mkdir "%stage%\supabase" || exit /b 1
copy /Y tools\email-only.jsonc "%stage%\supabase\config.jsonc" >nul || exit /b 1
set "cli=npx.cmd --yes supabase@3.6.0"
call %cli% config validate --workdir "%stage%" || exit /b 1
call %cli% db query --remote=%ref% --read-only --file supabase/tests/verify_deployment.sql || exit /b 1
call %cli% config diff --remote=%ref% --workdir "%stage%" || exit /b 1
if /I "%~1"=="preview" exit /b 0
echo Only add yumehub://auth/callback to an empty redirect list. Stop if another redirect would be removed.
echo Entries marked remote-only are not pushed. No template or database changes.
choice /M "Apply the Android callback"
if errorlevel 2 exit /b 1
if not errorlevel 1 exit /b 1
call %cli% config push --remote=%ref% --workdir "%stage%" --yes || exit /b 1
call %cli% config diff --remote=%ref% --workdir "%stage%" || exit /b 1
echo Check that no updates remain. Remote-only defaults are expected.
