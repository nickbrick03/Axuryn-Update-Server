param(
    [string]$ReleaseDir = "..\Axuryn-Studio\release",
    [string]$SshTarget = "root@updates.axuryn.de",
    [string]$RemoteDir = "/docker/axuryn-update-server/artifacts/axuryn-studio"
)

$ErrorActionPreference = "Stop"

$resolvedReleaseDir = Resolve-Path $ReleaseDir
$latestFile = Join-Path $resolvedReleaseDir "latest.yml"
if (-not (Test-Path $latestFile)) {
    throw "latest.yml was not found in $resolvedReleaseDir. Run npm run dist in Axuryn-Studio first."
}

$latestContent = Get-Content $latestFile -Raw
$pathMatch = [regex]::Match($latestContent, "(?m)^path:\s*(.+)$")
if (-not $pathMatch.Success) {
    throw "Could not find the installer path in latest.yml."
}

$installerName = $pathMatch.Groups[1].Value.Trim()
$installerFile = Join-Path $resolvedReleaseDir $installerName
$blockmapFile = "$installerFile.blockmap"

foreach ($file in @($latestFile, $installerFile, $blockmapFile)) {
    if (-not (Test-Path $file)) {
        throw "Required release artifact is missing: $file"
    }
}

ssh $SshTarget "mkdir -p '$RemoteDir'"
scp $latestFile $installerFile $blockmapFile "${SshTarget}:$RemoteDir/"

Write-Host "Uploaded release artifacts to ${SshTarget}:$RemoteDir"
Write-Host "Verify: https://updates.axuryn.de/axuryn-studio/latest.yml"
