@echo off
setlocal
cd /d "%~dp0.." || exit /b 1
call npx.cmd --yes supabase@3.6.0 db query --remote=dvokasvpjihptiwgkrvu --read-only --file supabase/tests/verify_sync.sql
exit /b %errorlevel%
