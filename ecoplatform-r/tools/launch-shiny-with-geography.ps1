# Usage: ./tools/launch-shiny-with-geography.ps1 -ReferenceRoot <local-reference-folder>
# Optional: -RuntimeRoot <existing-runtime> -Port 8797
# Set ECODATA_R_LIBRARY when using a separate development dependency library.
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ReferenceRoot,
    [string]$RuntimeRoot = '',
    [ValidateRange(1024, 65535)]
    [int]$Port = 8791
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $ReferenceRoot -PathType Container)) {
    throw 'The local geographic reference directory does not exist.'
}
$referenceDirectory = (Resolve-Path -LiteralPath $ReferenceRoot).ProviderPath
if ($referenceDirectory -match '(^[\\/]{2}|[\\/](Dropbox|OneDrive[^\\/]*)[\\/])') {
    throw 'Geographic references require a local non-synchronised directory.'
}
$env:ECODATA_GEOGRAPHIC_REFERENCE_ROOT = $referenceDirectory
$env:ECODATA_PORT = [string]$Port
if ($RuntimeRoot) { $env:ECODATA_RUNTIME_ROOT = $RuntimeRoot }
$rscriptCommand = Get-Command Rscript.exe -ErrorAction Stop
Push-Location (Split-Path -Parent $PSScriptRoot)
try {
    & $rscriptCommand.Source --vanilla (Join-Path $PSScriptRoot 'launch-shiny.R')
    $launchExitCode = $LASTEXITCODE
} finally {
    Pop-Location
}
exit $launchExitCode
