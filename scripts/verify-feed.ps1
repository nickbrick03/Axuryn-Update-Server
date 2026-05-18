param(
    [string]$BaseUrl = "https://updates.axuryn.de/axuryn-studio/"
)

$ErrorActionPreference = "Stop"

$normalizedBaseUrl = $BaseUrl.TrimEnd("/")
$latestUrl = "$normalizedBaseUrl/latest.yml"

Write-Host "Checking $latestUrl"
$latestResponse = Invoke-WebRequest -Uri $latestUrl -UseBasicParsing
if ($latestResponse.StatusCode -ne 200) {
    throw "latest.yml returned HTTP $($latestResponse.StatusCode)"
}

$pathMatch = [regex]::Match($latestResponse.Content, "(?m)^path:\s*(.+)$")
if (-not $pathMatch.Success) {
    throw "Could not find installer path in latest.yml."
}

$installerName = $pathMatch.Groups[1].Value.Trim()
$installerUrl = "$normalizedBaseUrl/$installerName"
$blockmapUrl = "$installerUrl.blockmap"

foreach ($url in @($installerUrl, $blockmapUrl)) {
    Write-Host "Checking $url"
    $response = Invoke-WebRequest -Uri $url -Method Head -UseBasicParsing
    if ($response.StatusCode -ne 200) {
        throw "$url returned HTTP $($response.StatusCode)"
    }
}

Write-Host "Update feed is reachable and complete."
