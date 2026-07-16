#!/usr/bin/env pwsh
# SmartMessage PROD MTA Bookmark Script
# Rendered by ansible role `customer-docs` — do not edit by hand.
# Regenerate with: ansible-playbook -i customers/smartmessage/k8s.yml playbooks/docs.yml

param(
    [switch]$Open = $false
)

$EnvName = "PROD MTA"
$NodeIP  = "10.111.73.71"

# Env-specific bookmark groups — Chrome subfolder under SmartMessage/$EnvName/<group>
$groups = @(
    @{
        name = "MTA Management"
        items = @(
            @{ name = "MTA Management Console (PROD MTA)"; url = "http://10.111.73.71:30880" }
        )
    }
    @{
        name = "K8s Management"
        items = @(
            @{ name = "Hubble UI"; url = "http://10.111.73.71:31235" }
        )
    }
    @{
        name = "Observability"
        items = @(
            @{ name = "Grafana"; url = "http://10.111.73.71:32080" }
            @{ name = "Nginx Logs (Loki)"; url = "http://10.111.73.71:32080/dashboards?folder=SmartMessage" }
            @{ name = "Grafana — SmartMessage folder"; url = "http://10.111.73.71:32080/dashboards?folder=SmartMessage" }
            @{ name = "Prometheus"; url = "http://10.111.73.71:31777" }
            @{ name = "Kibana"; url = "http://10.111.73.71:30602" }
            @{ name = "Elasticsearch"; url = "http://10.111.73.71:30909" }
            @{ name = "Jaeger"; url = "http://10.111.73.71:31388" }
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
