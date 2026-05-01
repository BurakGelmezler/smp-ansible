#!/usr/bin/env pwsh
# SmartMessage Zurich Bookmark Script
# Rendered by ansible role `customer-docs` — do not edit by hand.
# Regenerate with: ansible-playbook -i customers/zurich/k8s.yml playbooks/docs.yml

param(
    [switch]$Open = $false
)

$EnvName = "Zurich"
$NodeIP  = "192.168.74.50"

$services = @(
    @{ name = "Rancher"; url = "https://192.168.74.50:31443" }
    @{ name = "ArgoCD"; url = "http://192.168.74.50:31180" }
    @{ name = "Longhorn Storage"; url = "http://192.168.74.50:32088" }
    @{ name = "Grafana"; url = "http://192.168.74.50:32080" }
    @{ name = "Prometheus"; url = "http://192.168.74.50:31777" }
    @{ name = "Kibana"; url = "http://192.168.74.50:30602" }
    @{ name = "Elasticsearch"; url = "http://192.168.74.50:30909" }
    @{ name = "Jaeger"; url = "http://192.168.74.50:31388" }
    @{ name = "Hubble UI"; url = "http://192.168.74.50:31235" }
    @{ name = "APM Server"; url = "http://192.168.74.50:31200" }
    @{ name = "OTel gRPC"; url = "http://192.168.74.50:32417" }
    @{ name = "OTel HTTP"; url = "http://192.168.74.50:32418" }
    @{ name = "RabbitMQ Mgmt"; url = "http://192.168.74.50:32466" }
    @{ name = "HAProxy Stats"; url = "http://192.168.74.50:30989/stats" }
    @{ name = "Vault"; url = "http://192.168.74.50:30820" }
)

function Get-ChromeBookmarksPath {
    if ($IsMacOS) { return "$HOME/Library/Application Support/Google/Chrome/Default/Bookmarks" }
    if ($IsWindows) { return "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Bookmarks" }
    return "$HOME/.config/google-chrome/Default/Bookmarks"
}

$bookmarksPath = Get-ChromeBookmarksPath
if (-not (Test-Path $bookmarksPath)) {
    Write-Warning "Chrome bookmarks file not found at: $bookmarksPath"
    Write-Warning "Only the -Open flag will work."
} else {
    $bookmarks = Get-Content $bookmarksPath -Raw | ConvertFrom-Json
    $barFolder = $bookmarks.roots.bookmark_bar

    $smp = $barFolder.children | Where-Object { $_.name -eq "SmartMessage" }
    if (-not $smp) {
        $smp = [pscustomobject]@{
            name = "SmartMessage"; type = "folder"
            children = @(); date_added = (Get-Date).ToFileTime().ToString()
        }
        $barFolder.children += $smp
    }
    $envFolder = $smp.children | Where-Object { $_.name -eq $EnvName }
    if (-not $envFolder) {
        $envFolder = [pscustomobject]@{
            name = $EnvName; type = "folder"
            children = @(); date_added = (Get-Date).ToFileTime().ToString()
        }
        $smp.children = @($smp.children) + $envFolder
    }

    $entries = @()
    $entries += $services | ForEach-Object {
        [pscustomobject]@{
            name = $_.name; type = "url"; url = $_.url
            date_added = (Get-Date).ToFileTime().ToString()
        }
    }
    $envFolder.children = $entries

    if ($bookmarks.PSObject.Properties.Name -contains "checksum") {
        $bookmarks.checksum = ""
    }
    $bookmarks | ConvertTo-Json -Depth 20 | Set-Content -Path $bookmarksPath -Encoding UTF8
    Write-Host "Bookmarks updated under SmartMessage/$EnvName ($($services.Count) entries)."
    Write-Host "Restart Chrome if you don't see them right away."
}

if ($Open) {
    foreach ($svc in $services) {
        Write-Host "Opening $($svc.name)"
        if ($IsMacOS) { open $svc.url }
        elseif ($IsWindows) { Start-Process $svc.url }
        else { xdg-open $svc.url }
        Start-Sleep -Milliseconds 250
    }
}
