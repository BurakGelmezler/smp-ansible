#!/usr/bin/env pwsh
# SmartMessage UAT Bookmark Script
# Rendered by ansible role `customer-docs` — do not edit by hand.
# Regenerate with: ansible-playbook -i customers/uat/k8s.yml playbooks/docs.yml

param(
    [switch]$Open = $false
)

$EnvName = "UAT"
$NodeIP  = "10.111.109.10"

$services = @(
    @{ name = "Platform UI"; url = "http://uat-app.aka.sm/ui/account/login" }
    @{ name = "Common Swagger"; url = "http://uat-api.aka.sm/common/swagger/index.html" }
    @{ name = "CDN"; url = "http://uat-cdn.aka.sm" }
    @{ name = "Rancher"; url = "https://10.111.109.10:31443" }
    @{ name = "ArgoCD"; url = "http://10.111.109.10:31080" }
    @{ name = "Hubble UI"; url = "http://10.111.109.10:31235" }
    @{ name = "Longhorn Storage"; url = "http://10.111.109.10:32088" }
    @{ name = "Grafana"; url = "http://10.111.109.10:32080" }
    @{ name = "Prometheus"; url = "http://10.111.109.10:31777" }
    @{ name = "Kibana"; url = "http://10.111.109.10:30602" }
    @{ name = "Elasticsearch"; url = "http://10.111.109.10:30909" }
    @{ name = "Jaeger"; url = "http://10.111.109.10:31388" }
    @{ name = "APM (Kibana)"; url = "http://10.111.109.10:30602/app/apm" }
    @{ name = "Uptime (Kibana)"; url = "http://10.111.109.10:30602/app/uptime" }
    @{ name = "Synthetics (Kibana)"; url = "http://10.111.109.10:30602/app/synthetics" }
    @{ name = "Logs (Kibana)"; url = "http://10.111.109.10:30602/app/observability-logs-explorer" }
    @{ name = "Vault"; url = "http://10.111.109.10:30820" }
    @{ name = "HAProxy Stats"; url = "http://10.111.109.10:30989/stats" }
    @{ name = "RabbitMQ Mgmt"; url = "http://10.111.109.10:32173" }
    @{ name = "Spark Master"; url = "http://10.111.109.27:8080" }
    @{ name = "Spark History"; url = "http://10.111.109.27:18080" }
    @{ name = "SeaweedFS"; url = "http://10.111.109.33:9333" }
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
