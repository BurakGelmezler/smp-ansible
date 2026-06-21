#!/usr/bin/env pwsh
# SmartMessage Albaraka Bookmark Script
# Rendered by ansible role `customer-docs` — do not edit by hand.
# Regenerate with: ansible-playbook -i customers/albaraka/data.yml playbooks/docs.yml
#
# TODO: $NodeIP değerini K8s VIP IP'si ile güncelle.

param(
    [switch]$Open = $false
)

$EnvName = "Albaraka"
$NodeIP  = "TODO_K8S_VIP"   # TODO: gerçek K8s kube-vip VIP IP

# Env-specific bookmark groups — Chrome subfolder under SmartMessage/$EnvName/<group>
$groups = @(
    @{
        name = "Platform & API"
        items = @(
            @{ name = "Platform UI"; url = "http://TODO_APGW/ui/account/login" }
        )
    }
    @{
        name = "K8s Management"
        items = @(
            @{ name = "ArgoCD"; url = "http://${NodeIP}:31180" }
            @{ name = "Longhorn Storage"; url = "http://${NodeIP}:32088" }
        )
    }
    @{
        name = "Observability"
        items = @(
            @{ name = "Grafana"; url = "http://${NodeIP}:32080" }
            @{ name = "Prometheus"; url = "http://${NodeIP}:31777" }
            @{ name = "Kibana"; url = "http://${NodeIP}:30602" }
            @{ name = "Jaeger"; url = "http://${NodeIP}:31388" }
            @{ name = "APM (Kibana)"; url = "http://${NodeIP}:30602/app/apm" }
            @{ name = "Logs (Kibana)"; url = "http://${NodeIP}:30602/app/observability-logs-explorer" }
        )
    }
    @{
        name = "Security"
        items = @(
            @{ name = "Vault"; url = "http://${NodeIP}:30820" }
            @{ name = "Harbor"; url = "https://harbor.albaraka.local" }
        )
    }
    @{
        name = "Ingress"
        items = @(
            @{ name = "HAProxy Stats"; url = "http://${NodeIP}:30989/stats" }
        )
    }
    @{
        name = "MQ"
        items = @(
            @{ name = "RabbitMQ Mgmt"; url = "http://${NodeIP}:31672" }
        )
    }
)

# Shared bookmark groups — rendered at SmartMessage/<group> root level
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

    $smp = $barFolder.children | Where-Object { $_.name -eq "SmartMessage" }
    if (-not $smp) {
        $smp = New-Folder "SmartMessage"
        $barFolder.children = @($barFolder.children) + $smp
    }
    $envFolder = $smp.children | Where-Object { $_.name -eq $EnvName }
    if ($envFolder) {
        $smp.children = @($smp.children | Where-Object { $_.name -ne $EnvName })
    }
    $envFolder = New-Folder $EnvName
    $smp.children = @($smp.children) + $envFolder

    $totalEntries = 0
    foreach ($g in $groups) {
        $subFolder = New-Folder $g.name
        $subFolder.children = $g.items | ForEach-Object { New-Bookmark $_.name $_.url }
        $envFolder.children = @($envFolder.children) + $subFolder
        $totalEntries += $g.items.Count
    }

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
