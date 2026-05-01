#!/usr/bin/env pwsh
# SmartMessage DEV Bookmark Script
# Rendered by ansible role `customer-docs` — do not edit by hand.
# Regenerate with: ansible-playbook -i customers/dev/k8s.yml playbooks/docs.yml

param(
    [switch]$Open = $false
)

$EnvName = "DEV"
$NodeIP  = "10.111.46.61"
$GwVIP   = "10.111.68.82"

$services = @(
    @{ name = "Platform UI"; url = "http://dev-app.aka.sm/ui/account/login" }
    @{ name = "Common Swagger"; url = "http://dev-api.aka.sm/common/swagger/index.html" }
    @{ name = "WebSDK Demo"; url = "http://dev-demo.aka.sm" }
    @{ name = "Rancher"; url = "https://10.111.46.61:31843" }
    @{ name = "ArgoCD"; url = "http://10.111.46.61:31080" }
    @{ name = "Hubble UI"; url = "http://10.111.46.61:31235" }
    @{ name = "Longhorn Storage"; url = "http://10.111.46.61:32088" }
    @{ name = "Grafana"; url = "http://10.111.46.61:32080" }
    @{ name = "Prometheus"; url = "http://10.111.46.61:31777" }
    @{ name = "Kibana"; url = "http://10.111.46.61:30602" }
    @{ name = "Elasticsearch"; url = "http://10.111.46.61:30909" }
    @{ name = "Jaeger"; url = "http://10.111.46.61:31388" }
    @{ name = "APM Server"; url = "http://10.111.46.61:31200" }
    @{ name = "OTel gRPC"; url = "http://10.111.46.61:32417" }
    @{ name = "OTel HTTP"; url = "http://10.111.46.61:32418" }
    @{ name = "APM (Kibana)"; url = "http://10.111.46.61:30602/app/apm" }
    @{ name = "Uptime (Kibana)"; url = "http://10.111.46.61:30602/app/uptime" }
    @{ name = "Synthetics (Kibana)"; url = "http://10.111.46.61:30602/app/synthetics" }
    @{ name = "Logs (Kibana)"; url = "http://10.111.46.61:30602/app/observability-logs-explorer" }
    @{ name = "Vault"; url = "http://10.111.46.61:30820" }
    @{ name = "SonarQube"; url = "http://10.111.46.61:30900" }
    @{ name = "Fortify SSC"; url = "http://10.111.46.61:30882/ssc/" }
    @{ name = "HAProxy Stats"; url = "http://10.111.46.61:30989" }
    @{ name = "RabbitMQ Mgmt"; url = "http://10.111.46.61:32291" }
    @{ name = "SMSC Mockup UI"; url = "http://10.111.46.61:30088" }
    @{ name = "MTA Management"; url = "http://10.111.46.61:30880" }
    @{ name = "Kafka UI"; url = "http://10.111.46.108:8080" }
    @{ name = "ClickHouse Play"; url = "http://10.111.46.111:8123/play" }
    @{ name = "IBM MQ Console"; url = "https://10.111.46.107:9443/ibmmq/console/" }
    @{ name = "Spark Master"; url = "http://10.111.46.110:8080" }
    @{ name = "Spark History"; url = "http://10.111.46.110:18080" }
    @{ name = "SeaweedFS"; url = "http://10.111.46.120:9333" }
)

# Swagger OAuth auto-login bookmarklet (paste address bar after Swagger UI loads)
$swaggerBookmarklet = "javascript:(function(){var f=function(id,v){var e=document.getElementById(id);if(e&&e.value!==v){var s=Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype,'value').set;s.call(e,v);e.dispatchEvent(new Event('input',{bubbles:true}));e.dispatchEvent(new Event('change',{bubbles:true}))}};f('oauth_username','ceren.budak1@smartmessage.com');f('oauth_password','Eu7lEi(f');f('client_id_password','API_EXT_CLIENT_DevAccount');f('client_secret_password','568eafb4663c4c728a01b3d400e9a58a')})();"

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
    $entries += [pscustomobject]@{
        name = "Swagger Auto-Login"; type = "url"; url = $swaggerBookmarklet
        date_added = (Get-Date).ToFileTime().ToString()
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
