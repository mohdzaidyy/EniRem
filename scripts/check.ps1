$ErrorActionPreference = 'Stop'

Write-Host 'Running flutter analyze...'
flutter analyze
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host 'Running flutter test...'
flutter test
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host 'All checks passed.'
