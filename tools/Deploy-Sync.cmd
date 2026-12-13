@echo off
setlocal
cd /d "%~dp0.." || exit /b 1
set "ref=dvokasvpjihptiwgkrvu"
set "stage=%TEMP%\YumeHub-%RANDOM%-%RANDOM%"
if exist "%stage%" exit /b 1
mkdir "%stage%\supabase\templates" || exit /b 1
mkdir "%stage%\supabase\migrations" || exit /b 1
copy /Y tools\email-only.jsonc "%stage%\supabase\config.jsonc" >nul || exit /b 1
copy /Y supabase\templates\*.html "%stage%\supabase\templates\" >nul || exit /b 1
copy /Y supabase\migrations\202612130001_private_profiles.sql "%stage%\supabase\migrations\" >nul || exit /b 1
node -e "if(require('crypto').createHash('sha256').update(require('fs').readFileSync(process.argv[1])).digest('hex').toUpperCase()!=='2DD53D0586D18EC0351C091017BBCBDD5E464311203F12CFD2E79C03407A978E')throw Error('Migration changed')" "%stage%\supabase\migrations\202612130001_private_profiles.sql" || exit /b 1
copy /Y supabase\migrations\202612130002_private_libraries.sql "%stage%\supabase\migrations\" >nul || exit /b 1
node -e "if(require('crypto').createHash('sha256').update(require('fs').readFileSync(process.argv[1])).digest('hex').toUpperCase()!=='2D29E3352FB54840947B1FE626057A01BA792EA28F85900A2738003FBDA0B0EE')throw Error('Migration changed')" "%stage%\supabase\migrations\202612130002_private_libraries.sql" || exit /b 1
set "cli=npx.cmd --yes supabase@3.6.0"
call %cli% config validate --workdir "%stage%" || exit /b 1
call %cli% db push --remote=%ref% --dry-run --skip-vault --workdir "%stage%" || exit /b 1
if /I "%~1"=="preview" exit /b 0
choice /M "Apply the reviewed YumeHub private library migration only"
if errorlevel 2 exit /b 1
if not errorlevel 1 exit /b 1
call %cli% db push --remote=%ref% --skip-vault --workdir "%stage%" --yes || exit /b 1
call %cli% db push --remote=%ref% --dry-run --skip-vault --workdir "%stage%" || exit /b 1
call tools\Verify-Sync.cmd || exit /b 1

