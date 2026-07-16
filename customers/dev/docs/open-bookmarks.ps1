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

# Env-specific bookmark groups — Chrome subfolder under SmartMessage/$EnvName/<group>
$groups = @(
    @{
        name = "Platform & API"
        items = @(
            @{ name = "Platform UI"; url = "http://dev-app.aka.sm/ui/account/login" }
            @{ name = "Common Swagger"; url = "http://dev-api.aka.sm/common/swagger/index.html" }
            @{ name = "WebSDK Demo"; url = "http://dev-demo.aka.sm/wsdk/" }
        )
    }
    @{
        name = "K8s Management"
        items = @(
            @{ name = "Rancher"; url = "https://10.111.46.61:31843" }
            @{ name = "ArgoCD"; url = "http://10.111.46.61:31080" }
            @{ name = "Hubble UI"; url = "http://10.111.46.61:31235" }
            @{ name = "Longhorn Storage"; url = "http://10.111.46.61:32088" }
        )
    }
    @{
        name = "Observability"
        items = @(
            @{ name = "Grafana"; url = "http://10.111.46.61:32080" }
            @{ name = "Nginx Logs (Loki)"; url = "http://10.111.46.61:32080/dashboards?folder=SmartMessage" }
            @{ name = "Prometheus"; url = "http://10.111.46.61:31777" }
            @{ name = "Kibana"; url = "http://10.111.46.61:30602" }
            @{ name = "Jaeger"; url = "http://10.111.46.61:31388" }
            @{ name = "Langfuse (LLM traces)"; url = "http://10.111.46.61:30300" }
            @{ name = "APM (Kibana)"; url = "http://10.111.46.61:30602/app/apm" }
            @{ name = "Uptime (Kibana)"; url = "http://10.111.46.61:30602/app/uptime" }
            @{ name = "Synthetics (Kibana)"; url = "http://10.111.46.61:30602/app/synthetics" }
            @{ name = "Logs (Kibana)"; url = "http://10.111.46.61:30602/app/observability-logs-explorer" }
        )
    }
    @{
        name = "Security"
        items = @(
            @{ name = "Vault"; url = "http://10.111.46.61:30820" }
            @{ name = "SonarQube"; url = "http://10.111.46.61:30900" }
            @{ name = "Fortify SSC"; url = "http://10.111.46.61:30882/ssc/" }
            @{ name = "GitLab Archive"; url = "http://10.111.46.61:30950" }
        )
    }
    @{
        name = "Ingress"
        items = @(
            @{ name = "HAProxy Stats"; url = "http://10.111.46.61:30989" }
        )
    }
    @{
        name = "MQ"
        items = @(
            @{ name = "RabbitMQ Mgmt"; url = "http://10.111.46.61:31672" }
            @{ name = "Kafka UI"; url = "http://10.111.46.108:8080" }
            @{ name = "IBM MQ Console"; url = "https://10.111.46.107:9443/ibmmq/console/" }
        )
    }
    @{
        name = "Data Layer"
        items = @(
            @{ name = "ClickHouse Play"; url = "http://10.111.46.111:8123/play" }
            @{ name = "SeaweedFS"; url = "http://10.111.46.120:9333" }
            @{ name = "Spark Master"; url = "http://10.111.46.110:8080" }
            @{ name = "Spark History"; url = "http://10.111.46.110:18080" }
        )
    }
    @{
        name = "MTA"
        items = @(
            @{ name = "MTA Management"; url = "http://10.111.46.61:30880" }
        )
    }
    @{
        name = "Mockup"
        items = @(
            @{ name = "SMSC Mockup UI"; url = "http://10.111.46.61:30088" }
        )
    }
)

# Shared bookmark groups — rendered at SmartMessage/<group> root level
# (sibling to env folders). Cross-env org links (GitLab/GitHub/vCenter/ESXi)
# that aren't tied to a specific cluster.
$sharedGroups = @(
    @{
        name = "Other"
        items = @(
            @{ name = "GitLab"; url = "https://gitlab.com/smartmessage" }
            @{ name = "GitHub"; url = "https://github.com/smartmessage" }
            @{ name = "vCenter"; url = "https://10.111.109.150" }
            @{ name = "ESXi 82"; url = "https://10.111.109.82/ui" }
            @{ name = "ESXi 83"; url = "https://10.111.109.83/ui" }
        )
    }
)
# Swagger OAuth auto-login bookmarklet (paste in address bar after Swagger UI loads)
$swaggerBookmarklet = "javascript:(function(){var f=function(id,v){var e=document.getElementById(id);if(e&&e.value!==v){var s=Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype,'value').set;s.call(e,v);e.dispatchEvent(new Event('input',{bubbles:true}));e.dispatchEvent(new Event('change',{bubbles:true}))}};f('oauth_username','ceren.budak1@smartmessage.com');f('oauth_password','Eu7lEi(f');f('client_id_password','API_EXT_CLIENT_DevAccount');f('client_secret_password','568eafb4663c4c728a01b3d400e9a58a')})();"

# --- Chrome bookmark generation (cross-platform: macOS/Windows) ---
function Get-ChromeBookmarksPath {
    if ($IsMacOS) { return "$HOME/Library/Application Support/Google/Chrome/Default/Bookmarks" }
    if ($IsWindows) { return "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Bookmarks" }
    return "$HOME/.config/google-chrome/Default/Bookmarks"
}

function New-Folder($name) {
    [pscustomobject]@{
        name = $name; type = "folder"
        children = @(); date_added = (Get-Date).ToFileTime().ToString()
    }
}

function New-Bookmark($name, $url) {
    [pscustomobject]@{
        name = $name; type = "url"; url = $url
        date_added = (Get-Date).ToFileTime().ToString()
    }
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
        $smp = New-Folder "SmartMessage"
        $barFolder.children = @($barFolder.children) + $smp
    }
    $envFolder = $smp.children | Where-Object { $_.name -eq $EnvName }
    if ($envFolder) {
        # wipe + rebuild for idempotent re-runs
        $smp.children = @($smp.children | Where-Object { $_.name -ne $EnvName })
    }
    $envFolder = New-Folder $EnvName
    $smp.children = @($smp.children) + $envFolder

    # Build env-local subfolders under SmartMessage/$EnvName/
    $totalEntries = 0
    foreach ($g in $groups) {
        $subFolder = New-Folder $g.name
        $subFolder.children = $g.items | ForEach-Object { New-Bookmark $_.name $_.url }
        $envFolder.children = @($envFolder.children) + $subFolder
        $totalEntries += $g.items.Count
    }

    # Swagger bookmarklet (top-level inside env folder)
    $envFolder.children = @($envFolder.children) + (New-Bookmark "Swagger Auto-Login" $swaggerBookmarklet)
    $totalEntries += 1

    # Shared groups — sibling to env folder, NOT inside it. Idempotent: each
    # shared group is wiped + rebuilt so re-runs don't accumulate duplicates.
    $sharedEntries = 0
    foreach ($g in $sharedGroups) {
        $existing = $smp.children | Where-Object { $_.name -eq $g.name }
        if ($existing) {
            $smp.children = @($smp.children | Where-Object { $_.name -ne $g.name })
        }
        $sharedFolder = New-Folder $g.name
        $sharedFolder.children = $g.items | ForEach-Object { New-Bookmark $_.name $_.url }
        $smp.children = @($smp.children) + $sharedFolder
        $sharedEntries += $g.items.Count
    }

    if ($bookmarks.PSObject.Properties.Name -contains "checksum") {
        $bookmarks.checksum = ""
    }
    $bookmarks | ConvertTo-Json -Depth 30 | Set-Content -Path $bookmarksPath -Encoding UTF8
    Write-Host "Bookmarks updated: SmartMessage/$EnvName ($totalEntries entries across $($groups.Count) groups) + SmartMessage/<shared> ($sharedEntries entries across $($sharedGroups.Count) groups)."
    Write-Host "Restart Chrome if you don't see them right away."
}

if ($Open) {
    foreach ($g in $groups) {
        foreach ($svc in $g.items) {
            Write-Host "Opening [$EnvName/$($g.name)] $($svc.name)"
            if ($IsMacOS) { open $svc.url }
            elseif ($IsWindows) { Start-Process $svc.url }
            else { xdg-open $svc.url }
            Start-Sleep -Milliseconds 250
        }
    }
    foreach ($g in $sharedGroups) {
        foreach ($svc in $g.items) {
            Write-Host "Opening [shared/$($g.name)] $($svc.name)"
            if ($IsMacOS) { open $svc.url }
            elseif ($IsWindows) { Start-Process $svc.url }
            else { xdg-open $svc.url }
            Start-Sleep -Milliseconds 250
        }
    }
}
