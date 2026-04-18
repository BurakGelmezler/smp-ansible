#!/usr/bin/env pwsh
# SmartMessage Zurich PROD Environment Bookmark Script
# Tarih: 2026-04-17 | Version: 1.0
#
# Chrome bookmark klasorunde "SmartMessage/ZRH" altinda tum Zurich servislerini olusturur.
# Opsiyonel -Open flag ile tum sayfalari browser'da acar.
#
# Kullanim:
#   pwsh open-bookmarks-zurich.ps1              # Sadece bookmark olustur
#   pwsh open-bookmarks-zurich.ps1 -Open        # Bookmark olustur + sayfalari ac

param(
    [switch]$Open = $false
)

$EnvName = "ZRH"
$NodeIP = "192.168.74.50"   # kube-vip control-plane VIP (NodePort services reachable via any node)
$GwVIP  = "10.12.9.50"      # Nginx API Gateway VIP (DMZ, customer-public-facing)

$services = @(
    # Platform & API — TEMP via NodePort on kube-vip VIP (customer DNS hazir degil)
    # Musteri DNS tamamlaninca https://<customer-domain>/... altina tasinacak
    @{ name = "Platform UI";      url = "http://$NodeIP`:32200" }           # smp-ui:8080 NodePort
    @{ name = "Router UI";        url = "http://$NodeIP`:32201" }           # smp-router-ui:8080 NodePort
    # Post-DNS (disabled until customer DNS + wildcard TLS wired):
    # @{ name = "Platform UI (prod)";    url = "https://app.<customer-domain>/ui/account/login" }
    # @{ name = "Common Swagger (prod)"; url = "https://api.<customer-domain>/common/swagger/index.html" }
    # @{ name = "CDN";                   url = "https://cdn.<customer-domain>" }
    # K8s Management
    @{ name = "Rancher";          url = "http://$NodeIP`:31843" }                 # cattle-system
    # Observability
    @{ name = "Grafana";          url = "http://$NodeIP`:32080" }
    @{ name = "Prometheus";       url = "http://$NodeIP`:31777" }
    @{ name = "Elasticsearch";    url = "https://$NodeIP`:30909" }                # ECK self-signed TLS
    @{ name = "Kibana";           url = "http://$NodeIP`:30602" }
    @{ name = "Jaeger";           url = "http://$NodeIP`:31388" }
    @{ name = "APM (Kibana)";     url = "http://$NodeIP`:30602/app/apm" }
    @{ name = "Uptime (Kibana)";  url = "http://$NodeIP`:30602/app/uptime" }
    @{ name = "Synthetics (Kibana)"; url = "http://$NodeIP`:30602/app/synthetics" }
    @{ name = "Logs (Kibana)";    url = "http://$NodeIP`:30602/app/observability-logs-explorer" }
    # Security
    @{ name = "Vault";            url = "http://$NodeIP`:30820" }
    # Infra
    @{ name = "HAProxy Stats";    url = "http://$NodeIP`:30989" }
    @{ name = "RabbitMQ Mgmt";    url = "http://$NodeIP`:32293" }                 # via HAProxy (smp-ingress)
    # Object Storage (SeaweedFS single-node, ZRH-Y-SWFS-01)
    @{ name = "SeaweedFS Master"; url = "http://192.168.74.37:9333" }
    @{ name = "SeaweedFS Filer";  url = "http://192.168.74.37:8888" }
    @{ name = "SeaweedFS S3";     url = "http://192.168.74.37:8333" }
)

# Swagger OAuth auto-login bookmarklet (PLACEHOLDER - musteri credentials girildiginde doldur)
$swaggerBookmarklet = "javascript:(function(){var f=function(id,v){var e=document.getElementById(id);if(e&&e.value!==v){var s=Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype,'value').set;s.call(e,v);e.dispatchEvent(new Event('input',{bubbles:true}));e.dispatchEvent(new Event('change',{bubbles:true}))}};f('oauth_username','<ZURICH_TEST_USER>');f('oauth_password','<ZURICH_TEST_PASS>');f('client_id_password','API_EXT_CLIENT_ZurichAccount');f('client_secret_password','<ZURICH_CLIENT_SECRET>')})();"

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

function Update-Bookmarks {
    $bookmarkPath = Get-BookmarkPath
    if (-not (Test-Path $bookmarkPath)) {
        Write-Host "  Chrome bookmark dosyasi bulunamadi: $bookmarkPath" -ForegroundColor Red
        return
    }

    $data = Get-Content $bookmarkPath -Raw | ConvertFrom-Json -AsHashtable
    $bar = $data.roots.bookmark_bar
    $children = [System.Collections.ArrayList]@($bar.children)

    # SmartMessage root folder
    $smFolder = $children | Where-Object { $_.name -eq "SmartMessage" }
    if (-not $smFolder) {
        $ts = [long]([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()) * 1000 + 13000000000000000
        $smFolder = @{
            children = @(); date_added = "$ts"; date_last_used = "0"
            date_modified = "$ts"; guid = [guid]::NewGuid().ToString()
            id = "$($ts % 1000000)"; name = "SmartMessage"; type = "folder"
        }
        $children.Insert(0, $smFolder) | Out-Null
    }

    $smChildren = [System.Collections.ArrayList]@($smFolder.children)

    # ZRH klasoru varsa kaldir (rebuild)
    $existingEnv = $smChildren | Where-Object { $_.name -eq $EnvName }
    if ($existingEnv) { $smChildren.Remove($existingEnv) | Out-Null }

    $ts = [long]([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()) * 1000 + 13000000000000000

    function New-Bookmark($name, $url) {
        $script:ts++
        return @{
            date_added = "$($script:ts)"; date_last_used = "0"
            guid = [guid]::NewGuid().ToString(); id = "$($script:ts % 1000000)"
            name = $name; type = "url"; url = $url
        }
    }

    # ZRH bookmarks
    $envItems = @()
    foreach ($svc in $services) {
        $envItems += New-Bookmark $svc.name $svc.url
    }
    # Swagger OAuth bookmarklet
    $envItems += New-Bookmark "Swagger Auto-Login" $swaggerBookmarklet

    $ts++
    $envFolder = @{
        children = $envItems; date_added = "$ts"; date_last_used = "0"
        date_modified = "$ts"; guid = [guid]::NewGuid().ToString()
        id = "$($ts % 1000000)"; name = $EnvName; type = "folder"
    }
    $smChildren.Insert(0, $envFolder) | Out-Null
    $smFolder.children = $smChildren.ToArray()
    $bar.children = $children.ToArray()

    $json = $data | ConvertTo-Json -Depth 20
    Set-Content -Path $bookmarkPath -Value $json -Encoding UTF8

    Write-Host "  ZRH bookmark'lari guncellendi ($($services.Count) servis + bookmarklet)" -ForegroundColor Green
}

function Open-Services {
    Write-Host ""
    Write-Host "  ZRH sayfalari aciliyor..." -ForegroundColor Cyan
    foreach ($svc in $services) {
        Start-Process $svc.url
        Write-Host "    $($svc.name)" -ForegroundColor DarkGray
        Start-Sleep -Milliseconds 500
    }
}

# --- Main ---
Write-Host ""
Write-Host "  SmartMessage Zurich PROD Bookmark Manager" -ForegroundColor White
Write-Host ""

Update-Bookmarks

if ($Open) {
    Open-Services
}

Write-Host ""
Write-Host "  Tamamlandi." -ForegroundColor Green
Write-Host ""
