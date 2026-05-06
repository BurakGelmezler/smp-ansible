#!/usr/bin/env pwsh
# SmartMessage PROD Bookmark Script
# Rendered by ansible role `customer-docs` — do not edit by hand.
# Regenerate with: ansible-playbook -i customers/smartmessage/k8s.yml playbooks/docs.yml

param(
    [switch]$Open = $false
)

$EnvName = "PROD"
$NodeIP  = "10.51.165.163"
$GwVIP   = "45.145.21.168"

# Bookmark groups — each group becomes a Chrome subfolder under SmartMessage/$EnvName
$groups = @(
    @{
        name = "Platform & API"
        items = @(
            @{ name = "Platform UI"; url = "https://app.smartmessage.com/ui/account/login" }
            @{ name = "Common Swagger"; url = "https://api.smartmessage.com/common/swagger/index.html" }
            @{ name = "API Gateway"; url = "https://api.smartmessage.com/" }
        )
    }
    @{
        name = "K8s Management"
        items = @(
            # Rancher HTTPS NodePort 31843 — Mac'ten unreachable (Bulutistan firewall).
            # Local: kubectl -n cattle-system port-forward svc/rancher 8443:443 -> https://localhost:8443
            @{ name = "Rancher (port-forward to localhost:8443)"; url = "https://localhost:8443" }
            @{ name = "ArgoCD"; url = "http://10.51.165.163:31080" }
            @{ name = "Hubble UI"; url = "http://10.51.165.163:31235" }
            @{ name = "Longhorn Storage"; url = "http://10.51.165.163:32088" }
        )
    }
    @{
        name = "Observability"
        items = @(
            @{ name = "Grafana"; url = "http://10.51.165.163:32080" }
            @{ name = "Prometheus"; url = "http://10.51.165.163:31777" }
            @{ name = "Kibana"; url = "http://10.51.165.163:30602" }
            @{ name = "Elasticsearch"; url = "http://10.51.165.163:30909" }
            @{ name = "Jaeger"; url = "http://10.51.165.163:31388" }
            @{ name = "APM (Kibana)"; url = "http://10.51.165.163:30602/app/apm" }
            @{ name = "Uptime (Kibana)"; url = "http://10.51.165.163:30602/app/uptime" }
            @{ name = "Synthetics (Kibana)"; url = "http://10.51.165.163:30602/app/synthetics" }
            @{ name = "Logs (Kibana)"; url = "http://10.51.165.163:30602/app/observability-logs-explorer" }
        )
    }
    @{
        name = "Security"
        items = @(
            @{ name = "Vault (VIP)"; url = "http://10.51.165.160:30820" }
            @{ name = "Vault (worker)"; url = "http://10.51.165.163:30820" }
        )
    }
    @{
        name = "Ingress"
        items = @(
            @{ name = "HAProxy Stats"; url = "http://10.51.165.163:30989" }
            @{ name = "RabbitMQ Mgmt (HAProxy NoSSL)"; url = "http://10.51.165.163:31672" }
            @{ name = "RabbitMQ Mgmt (HAProxy SSL)"; url = "https://10.51.165.163:31671" }
        )
    }
    @{
        name = "Other"
        items = @(
            @{ name = "GitLab"; url = "https://gitlab.com/smartmessage" }
            @{ name = "GitHub"; url = "https://github.com/smartmessage" }
            # vCenter 10.51.165.150 internal-only (Bulutistan management network)
            @{ name = "vCenter (internal-only, VPN gerekli)"; url = "https://10.51.165.150" }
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

    # Build subfolders per group
    $totalEntries = 0
    foreach ($g in $groups) {
        $subFolder = New-Folder $g.name
        $subFolder.children = $g.items | ForEach-Object { New-Bookmark $_.name $_.url }
        $envFolder.children = @($envFolder.children) + $subFolder
        $totalEntries += $g.items.Count
    }


    if ($bookmarks.PSObject.Properties.Name -contains "checksum") {
        $bookmarks.checksum = ""
    }
    $bookmarks | ConvertTo-Json -Depth 30 | Set-Content -Path $bookmarksPath -Encoding UTF8
    Write-Host "Bookmarks updated: SmartMessage/$EnvName ($totalEntries entries across $($groups.Count) groups)."
    Write-Host "Restart Chrome if you don't see them right away."
}

if ($Open) {
    foreach ($g in $groups) {
        foreach ($svc in $g.items) {
            Write-Host "Opening [$($g.name)] $($svc.name)"
            if ($IsMacOS) { open $svc.url }
            elseif ($IsWindows) { Start-Process $svc.url }
            else { xdg-open $svc.url }
            Start-Sleep -Milliseconds 250
        }
    }
}
