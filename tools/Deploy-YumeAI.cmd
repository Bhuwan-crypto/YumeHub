@echo off
setlocal
cd /d "%~dp0.." || goto fail
set "project=dvokasvpjihptiwgkrvu"
if not exist "supabase\functions\yume-ai\index.ts" goto fail
echo Checking sign-in for YumeHub...
call npx.cmd --yes supabase@3.6.0 functions list --remote=%project% >nul
if errorlevel 1 (
  call npx.cmd --yes supabase@3.6.0 login || goto fail
)
echo Deploying only yume-ai. No database or email settings will be changed.
call npx.cmd --yes supabase@3.6.0 functions deploy yume-ai --remote=%project% --use-api || goto fail
if errorlevel 1 goto fail
call npx.cmd --yes supabase@3.6.0 functions list --remote=%project% | findstr /i "yume-ai" || goto fail
echo Function listed on %project%. Tap refresh in YumeAI to check the saved key.
pause
exit /b 0
:fail
echo Deployment unconfirmed. Please share the error above without credentials.
pause
exit /b 1
