param([switch]$PreviewOnly)
$ErrorActionPreference = 'Stop'
$ref = 'dvokasvpjihptiwgkrvu'
function Invoke-YumeSupabase {
  & npx.cmd --yes supabase@3.6.0 @args
  if ($LASTEXITCODE -ne 0) { throw "Supabase CLI failed. Review its output before retrying." }
}
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
  $files = @(Get-ChildItem supabase/migrations -File -Filter *.sql)
  if ($files.Count -ne 1 -or $files[0].Name -ne '202612130001_private_profiles.sql' -or
      (Get-FileHash $files[0].FullName).Hash -ne '2DD53D0586D18EC0351C091017BBCBDD5E464311203F12CFD2E79C03407A978E') {
    throw 'Migration set changed. Review the SQL before deploying.'
  }
  $stage = Join-Path $env:TEMP ("YumeHub-email-" + [guid]::NewGuid())
  $folder = Join-Path $stage 'supabase'
  New-Item -ItemType Directory -Path $folder -Force | Out-Null
  Copy-Item supabase/templates $folder -Recurse
  Copy-Item tools/email-only.jsonc (Join-Path $folder 'config.jsonc')
  Invoke-YumeSupabase config validate --workdir $stage
  Invoke-YumeSupabase db push "--remote=$ref" --dry-run --skip-vault
  Invoke-YumeSupabase config diff "--remote=$ref" --workdir $stage
  if ($PreviewOnly) { return }
  if ((Read-Host 'Review private profile migration and Android callback changes. Type APPLY to deploy') -cne 'APPLY') { return }
  Invoke-YumeSupabase db push "--remote=$ref" --skip-vault --yes
  Invoke-YumeSupabase config push "--remote=$ref" --workdir $stage --yes
  Invoke-YumeSupabase config diff "--remote=$ref" --workdir $stage
  Invoke-YumeSupabase db query "--remote=$ref" --read-only --file supabase/tests/verify_deployment.sql
} finally {
  Pop-Location
}
