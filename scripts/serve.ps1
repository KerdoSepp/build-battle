$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path

Get-Command rojo -ErrorAction Stop | Out-Null

Push-Location -LiteralPath $projectRoot
try {
    Write-Host 'Build Battle: localhost:34876 | Press Ctrl+C to stop Rojo.'
    & rojo serve default.project.json --color never
    if ($LASTEXITCODE -ne 0) { throw "Rojo failed (exit $LASTEXITCODE)." }
}
finally {
    Pop-Location
}
