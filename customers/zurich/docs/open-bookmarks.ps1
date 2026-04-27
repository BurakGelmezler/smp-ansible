#!/usr/bin/env pwsh
# SmartMessage ZURICH PROD Environment Bookmark Script
# Rendered by ansible role `customer-docs` — do not edit by hand.
# Regenerate with: ansible-playbook -i customers/zurich/k8s.yml playbooks/docs.yml
#
# Usage:
#   pwsh open-bookmarks.ps1           # create bookmarks only
#   pwsh open-bookmarks.ps1 -Open     # create bookmarks + open each tab

param(
    [switch]$Open = $false
)

$EnvName = "ZURICH"
$NodeIP  = "192.168.74.50"

$services = @(
    # K8s Management
    @{ name = "Rancher";           url = "https://$NodeIP`:31443" }
    @{ name = "ArgoCD";            url = "http://$NodeIP`:31180" }
    @{ name = "Longhorn Storage";  url = "http://$NodeIP`:32088" }

    # Observability
    @{ name = "Grafana";           url = "http://$NodeIP`:32080" }
    @{ name = "Prometheus";        url = "http://$NodeIP`:31777" }
    @{ name = "Kibana";            url = "http://$NodeIP`:30602" }
    @{ name = "Elasticsearch";     url = "http://$NodeIP`:30909" }
    @{ name = "Jaeger";            url = "http://$NodeIP`:31388" }
    @{ name = "Hubble UI";         url = "http://$NodeIP`:31235" }
    @{ name = "APM Server";        url = "http://$NodeIP`:31200" }
    @{ name = "OTel gRPC";         url = "http://$NodeIP`:32417" }
    @{ name = "OTel HTTP";         url = "http://$NodeIP`:32418" }

    # Data-layer management
    @{ name = "RabbitMQ Mgmt";     url = "http://$NodeIP`:32466" }
    @{ name = "HAProxy Stats";     url = "http://$NodeIP`:30989/stats" }
    @{ name = "Vault";             url = "http://$NodeIP`:30820" }

    # Customer / app URLs — uncomment when public DNS + wildcard TLS wired
    # @{ name = "Platform UI";     url = "https://smp-app.<customer-domain>/ui/account/login" }
    # @{ name = "API Swagger";     url = "https://smp-api.<customer-domain>/common/swagger/index.html" }
    # @{ name = "CDN";             url = "https://smp-cdn.<customer-domain>" }
)

# --- Chrome bookmark generation (cross-platform: macOS/Windows) ---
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

    # Ensure SmartMessage/<EnvName> folder chain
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
    # Replace children with the fresh service list
    $envFolder.children = $services | ForEach-Object {
        [pscustomobject]@{
            name = $_.name; type = "url"; url = $_.url
            date_added = (Get-Date).ToFileTime().ToString()
        }
    }

    # Chrome expects the checksum field wiped so it re-computes on next launch.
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
