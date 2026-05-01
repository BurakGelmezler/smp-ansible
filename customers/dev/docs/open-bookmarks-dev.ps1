#!/usr/bin/env pwsh
# SmartMessage DEV Bookmark Script
# Chrome bookmark klasorunde "SmartMessage/DEV" altinda DEV servislerini olusturur.
#
# Kullanim:
#   pwsh open-bookmarks-dev.ps1              # Sadece bookmark olustur
#   pwsh open-bookmarks-dev.ps1 -Open        # Bookmark olustur + sayfalari ac

param(
    [switch]$Open
)

$NodeIP = "10.111.46.61"

$services = @(
    # Platform & API (via API Gateway)
    @{ name = "Platform UI";      url = "http://dev-app.aka.sm/ui/account/login" }
    @{ name = "Common Swagger";   url = "http://dev-api.aka.sm/common/swagger/index.html" }
    @{ name = "WebSDK Demo";      url = "http://dev-demo.aka.sm" }
    # K8s Management
    @{ name = "Rancher";          url = "https://$NodeIP`:31843" }
    @{ name = "ArgoCD";           url = "http://$NodeIP`:31080" }
    @{ name = "Hubble UI";        url = "http://$NodeIP`:31235" }
    @{ name = "Longhorn UI";      url = "http://$NodeIP`:32088" }
    # Observability
    @{ name = "Grafana";          url = "http://$NodeIP`:32080" }
    @{ name = "Prometheus";       url = "http://$NodeIP`:31777" }
    @{ name = "Kibana";           url = "http://$NodeIP`:30602" }
    @{ name = "Jaeger";           url = "http://$NodeIP`:31388" }
    @{ name = "APM (Kibana)";     url = "http://$NodeIP`:30602/app/apm" }
    @{ name = "Uptime (Kibana)";  url = "http://$NodeIP`:30602/app/uptime" }
    @{ name = "Synthetics (Kibana)"; url = "http://$NodeIP`:30602/app/synthetics" }
    @{ name = "Logs (Kibana)";    url = "http://$NodeIP`:30602/app/observability-logs-explorer" }
    # Security
    @{ name = "Vault";            url = "http://$NodeIP`:30820" }
    @{ name = "SonarQube";        url = "http://$NodeIP`:30900" }
    @{ name = "Fortify SSC";      url = "http://$NodeIP`:30882/ssc/" }
    # Infra
    @{ name = "HAProxy Stats";    url = "http://$NodeIP`:30989" }
    @{ name = "RabbitMQ Mgmt";    url = "http://$NodeIP`:32291" }
    @{ name = "SMSC Mockup UI";   url = "http://$NodeIP`:30088" }
    @{ name = "MTA Management";   url = "http://$NodeIP`:30880" }
    # External VMs
    @{ name = "Kafka UI";         url = "http://10.111.46.108:8080" }
    @{ name = "ClickHouse Play";  url = "http://10.111.46.111:8123/play" }
    @{ name = "IBM MQ Console";   url = "https://10.111.46.107:9443/ibmmq/console/" }
    @{ name = "Spark Master";     url = "http://10.111.46.110:8080" }
    @{ name = "Spark History";    url = "http://10.111.46.110:18080" }
    @{ name = "SeaweedFS";        url = "http://10.111.46.120:9333" }
)

# Swagger OAuth auto-login bookmarklet
$swaggerBookmarklet = "javascript:(function(){var f=function(id,v){var e=document.getElementById(id);if(e&&e.value!==v){var s=Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype,'value').set;s.call(e,v);e.dispatchEvent(new Event('input',{bubbles:true}));e.dispatchEvent(new Event('change',{bubbles:true}))}};f('oauth_username','ceren.budak1@smartmessage.com');f('oauth_password','Eu7lEi(f');f('client_id_password','API_EXT_CLIENT_DevAccount');f('client_secret_password','568eafb4663c4c728a01b3d400e9a58a')})();"

# --- Chrome Bookmarks dosya yolu ---
function Get-BookmarkPath {
    if ($IsWindows -or $env:OS -eq "Windows_NT") {
        return "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Bookmarks"
    } elseif ($IsMacOS) {
        return "$HOME/Library/Application Support/Google/Chrome/Default/Bookmarks"
    } else {
        return "$HOME/.config/google-chrome/Default/Bookmarks"
    }
}

# --- Chrome Bookmark JSON guncelle ---
function Update-Bookmarks {
    $bookmarkPath = Get-BookmarkPath
    if (-not (Test-Path $bookmarkPath)) {
        Write-Host "  Chrome bookmark dosyasi bulunamadi: $bookmarkPath" -ForegroundColor Red
        return
    }

    $data = Get-Content $bookmarkPath -Raw | ConvertFrom-Json -AsHashtable
    $bar = $data.roots.bookmark_bar
    $children = [System.Collections.ArrayList]@($bar.children)

    # Mevcut SmartMessage klasorunu kaldir
    $existing = $children | Where-Object { $_.name -eq "SmartMessage" }
    if ($existing) { $children.Remove($existing) | Out-Null }

    $ts = [long]([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()) * 1000 + 13000000000000000

    function New-Bookmark($name, $url) {
        $script:ts++
        return @{
            date_added = "$($script:ts)"; date_last_used = "0"
            guid = [guid]::NewGuid().ToString(); id = "$($script:ts % 1000000)"
            name = $name; type = "url"; url = $url
        }
    }

    function New-Folder($name, $items) {
        $script:ts++
        return @{
            children = $items; date_added = "$($script:ts)"; date_last_used = "0"
            date_modified = "$($script:ts)"; guid = [guid]::NewGuid().ToString()
            id = "$($script:ts % 1000000)"; name = $name; type = "folder"
        }
    }

    # DEV servisleri
    $devItems = @()
    foreach ($svc in $services) {
        $devItems += New-Bookmark $svc.name $svc.url
    }
    $devItems += New-Bookmark "Swagger Auto-Login" $swaggerBookmarklet
    $devFolder = New-Folder "DEV" $devItems

    # Diger
    $otherItems = @(
        New-Bookmark "GitLab"   "https://gitlab.com/smartmessage"
        New-Bookmark "GitHub"   "https://github.com/smartmessage"
        New-Bookmark "vCenter"  "https://10.111.109.150"
        New-Bookmark "ESXi 82"  "https://10.111.109.82/ui"
        New-Bookmark "ESXi 83"  "https://10.111.109.83/ui"
    )
    $otherFolder = New-Folder "Diger" $otherItems

    $smFolder = New-Folder "SmartMessage" @($devFolder, $otherFolder)
    $children.Insert(0, $smFolder)
    $bar.children = $children.ToArray()

    $json = $data | ConvertTo-Json -Depth 20
    Set-Content -Path $bookmarkPath -Value $json -Encoding UTF8

    Write-Host "  Bookmark'lar guncellendi ($($services.Count) DEV servis + bookmarklet)" -ForegroundColor Green
}

# --- Browser'da ac ---
function Open-Services {
    Write-Host ""
    Write-Host "  DEV sayfalari aciliyor..." -ForegroundColor Cyan
    foreach ($svc in $services) {
        Start-Process $svc.url
        Write-Host "    $($svc.name)" -ForegroundColor DarkGray
        Start-Sleep -Milliseconds 500
    }
}

# --- Main ---
Write-Host ""
Write-Host "  SmartMessage DEV Bookmark Manager" -ForegroundColor White
Write-Host ""

Update-Bookmarks

if ($Open) {
    Open-Services
}

Write-Host ""
Write-Host "  Tamamlandi. (Degisikliklerin gorunmesi icin Chrome'u kapatip yeniden acin)" -ForegroundColor Green
Write-Host ""
