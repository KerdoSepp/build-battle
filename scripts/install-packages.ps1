$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$sourcemapPath = 'packages.sourcemap.json'
$packagesPath = 'Packages'
$placeholderPath = Join-Path $packagesPath '.gitkeep'

Push-Location -LiteralPath $projectRoot
try {
    & wally install
    if ($LASTEXITCODE -ne 0) { throw 'Wally package installation failed.' }

    # Wally removes the folder when there are no dependencies.
    New-Item -ItemType Directory -Path $packagesPath -Force | Out-Null

    # The type fixer treats every root file as a package link, including .gitkeep.
    if (Test-Path -LiteralPath $placeholderPath) {
        Remove-Item -LiteralPath $placeholderPath
    }

    & rojo sourcemap default.project.json --include-non-scripts --output $sourcemapPath
    if ($LASTEXITCODE -ne 0) { throw 'Package sourcemap generation failed.' }

    & wally-package-types --sourcemap $sourcemapPath $packagesPath
    if ($LASTEXITCODE -ne 0) { throw 'Wally package type generation failed.' }
}
finally {
    if (Test-Path -LiteralPath $packagesPath -PathType Container) {
        New-Item -ItemType File -Path $placeholderPath -Force | Out-Null
    }
    Pop-Location
}
