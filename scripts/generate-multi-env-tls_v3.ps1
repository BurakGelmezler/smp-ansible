# ==============================
# SmartMessage TLS Generator v3.1
# - env: prod + non-prod (sandbox)
# - SAN: K8s service DNS + IP SANs for cluster communication
# - EKU: serverAuth+clientAuth for all data-layer services (mongo RS, rabbit cluster, redis sentinel, patroni, etc.)
# - Outputs: BOTH .pem (Linux) AND .pfx (Windows) for all services
# - ES: server + client certs with correct EKU
# - Services: redis, mongo, rabbit, identity, kestrel, smtp, elasticsearch,
#             seaweedfs, dragonfly, postgresql, etcd
# - Internal self-signed CA, long validity, no external CA dependency
# ==============================

# Output directory — generate here, then copy contents to SM.Ansible/certs/
$sslDir   = "C:\opt\smart-tls"
$openssl  = "C:\Program Files\OpenSSL-Win64\bin\openssl.exe"

if (!(Test-Path $sslDir)) { New-Item -ItemType Directory -Force -Path $sslDir | Out-Null }
if (!(Test-Path $openssl)) {
    Write-Error "OpenSSL bulunamadi. https://slproweb.com/products/Win32OpenSSL.html adresinden yukleyin"
    exit 1
}

# ------------------------------
# Configurable SAN context
# ------------------------------
$namespaces     = @("smp")
$clusterDomains = @("cluster.local")

# Extra DNS SANs per service (optional)
$extraHostsByService = @{}

# IP SANs per environment — cluster node IPs for inter-node TLS
# Add all IPs that data-layer VMs/pods can use
$ipSansByEnv = @{
    "sandbox" = @(
        # Dev/Test VMs
        "10.111.46.141", "10.111.46.142", "10.111.46.143",
        # Dev infra VMs
        "10.111.46.120", "10.111.46.121",
        # K8s dev worker nodes
        "10.111.46.61", "10.111.46.62", "10.111.46.63",
        # K8s UAT worker nodes
        "10.111.46.131", "10.111.46.132", "10.111.46.133",
        # Localhost (always needed)
        "127.0.0.1"
    )
    "prod" = @(
        # Prod K8s workers
        "10.51.165.163", "10.51.165.164", "10.51.165.165", "10.51.165.166",
        # Prod K8s masters
        "10.51.165.161", "10.51.165.162",
        # Prod NFS
        "10.51.165.89",
        # Localhost
        "127.0.0.1"
    )
}

function New-SanList {
    param(
        [Parameter(Mandatory=$true)][string] $svcShortName,
        [Parameter(Mandatory=$true)][string] $envName
    )

    $sans = New-Object System.Collections.Generic.List[string]

    # 1) Existing pattern (backward compat)
    $sans.Add("$svcShortName.$envName.smp") | Out-Null

    # 2) K8s/OpenShift service DNS patterns
    $sans.Add("$svcShortName") | Out-Null
    $sans.Add("localhost") | Out-Null

    foreach ($ns in $namespaces) {
        $sans.Add("$svcShortName.$ns") | Out-Null
        $sans.Add("$svcShortName.$ns.svc") | Out-Null
        foreach ($cd in $clusterDomains) {
            $sans.Add("$svcShortName.$ns.svc.$cd") | Out-Null
        }
    }

    # 3) Wildcard for headless services (StatefulSet pods)
    foreach ($ns in $namespaces) {
        $sans.Add("*.$svcShortName.$ns.svc") | Out-Null
        foreach ($cd in $clusterDomains) {
            $sans.Add("*.$svcShortName.$ns.svc.$cd") | Out-Null
        }
    }

    # 4) Optional known external hosts
    if ($extraHostsByService.ContainsKey($svcShortName)) {
        foreach ($h in $extraHostsByService[$svcShortName]) {
            if (![string]::IsNullOrWhiteSpace($h)) { $sans.Add($h) | Out-Null }
        }
    }

    return $sans | Select-Object -Unique
}

function New-OpenSslConf {
    param(
        [Parameter(Mandatory=$true)][string] $cn,
        [Parameter(Mandatory=$true)][string[]] $sanDns,
        [Parameter(Mandatory=$true)][ValidateSet("server","client","serverAndClient")][string] $ekuMode,
        [string[]] $ipSans = @()
    )

    $eku = switch ($ekuMode) {
        "server"          { "serverAuth" }
        "client"          { "clientAuth" }
        "serverAndClient" { "serverAuth, clientAuth" }
    }

    $altLines = New-Object System.Text.StringBuilder
    for ($i=0; $i -lt $sanDns.Length; $i++) {
        $n = $i + 1
        [void]$altLines.AppendLine("DNS.$n = $($sanDns[$i])")
    }
    for ($i=0; $i -lt $ipSans.Length; $i++) {
        $n = $i + 1
        [void]$altLines.AppendLine("IP.$n = $($ipSans[$i])")
    }

    return @"
[ req ]
prompt = no
distinguished_name = dn
req_extensions = v3_req

[ dn ]
CN = $cn

[ v3_req ]
basicConstraints = CA:FALSE
keyUsage = digitalSignature, keyEncipherment
extendedKeyUsage = $eku
subjectAltName = @alt_names

[ alt_names ]
$($altLines.ToString().TrimEnd())
"@
}

# ------------------------------
# Root CA (create if missing)
# 25 year validity, RSA 4096
# ------------------------------
$caKey = Join-Path $sslDir "ca.key"
$caCrt = Join-Path $sslDir "ca.crt"
$caSrl = Join-Path $sslDir "ca.srl"

if (!(Test-Path $caKey) -or !(Test-Path $caCrt)) {
    Write-Host "Root CA uretilecek (RSA 4096, 25 yil)..."
    & "$openssl" req -x509 -new -nodes -sha256 -days 9125 `
        -subj "/CN=SmartMessage Internal Root CA/O=SmartMessage/OU=Infrastructure" `
        -newkey rsa:4096 `
        -keyout "$caKey" `
        -out "$caCrt"
    if ($LASTEXITCODE -ne 0) { Write-Error "Root CA uretilemedi"; exit 1 }
} else {
    Write-Host "Root CA mevcut, tekrar uretmiyorum."
}

# ------------------------------
# Environments + passwords
# ------------------------------
$matrix = @(
    @{ Env="sandbox"; Days=3650; Password="mvoK1e8klh34t9biSfDp" },
    @{ Env="prod";    Days=3650; Password="AQD6hOTjF20jM4QUfTTT" }
)

# Services that need serverAuth+clientAuth (cluster/replication TLS)
# MongoDB RS, RabbitMQ cluster, Redis Sentinel, PostgreSQL/Patroni, etcd, Dragonfly, SeaweedFS
$clusterServices = @("redis", "mongo", "rabbit", "postgresql", "etcd", "dragonfly", "seaweedfs")

# Services that only need serverAuth (client-facing TLS)
$serverOnlyServices = @("identity", "kestrel", "smtp", "elasticsearch")

# Client cert services (clientAuth EKU only)
$clientCertServices = @("elasticsearch-client")

foreach ($entry in $matrix) {
    $env  = $entry.Env
    $days = $entry.Days
    $pass = $entry.Password

    $envIps = @()
    if ($ipSansByEnv.ContainsKey($env)) {
        $envIps = $ipSansByEnv[$env]
    }

    Write-Host "`n==== ENV: $env ===="

    # 1) Cluster services — serverAuth + clientAuth + IP SANs
    foreach ($svc in $clusterServices) {

        $cn = "$svc.$env.smp"
        $baseName = "$svc.$env.smp"

        $keyPath  = Join-Path $sslDir "$baseName.key"
        $csrPath  = Join-Path $sslDir "$baseName.csr"
        $crtPath  = Join-Path $sslDir "$baseName.crt"
        $pemPath  = Join-Path $sslDir "$baseName.pem"
        $pfxPath  = Join-Path $sslDir "$baseName.pfx"
        $tmpConf  = Join-Path $sslDir "$baseName.conf"

        $sans = New-SanList -svcShortName $svc -envName $env
        $confContent = New-OpenSslConf -cn $cn -sanDns $sans -ekuMode "serverAndClient" -ipSans $envIps

        $confContent | Set-Content -Path $tmpConf -Encoding ascii

        Write-Host "  [$svc] serverAuth+clientAuth + $($envIps.Count) IP SANs"

        # CSR + KEY
        & "$openssl" req -new -nodes -newkey rsa:2048 `
            -keyout $keyPath `
            -out $csrPath `
            -config $tmpConf
        if ($LASTEXITCODE -ne 0) { Write-Error "CSR uretilemedi: $baseName"; continue }

        # CRT signed by CA
        & "$openssl" x509 -req -sha256 -days $days `
            -in $csrPath `
            -CA $caCrt `
            -CAkey $caKey `
            -CAcreateserial `
            -out $crtPath `
            -extensions v3_req `
            -extfile $tmpConf
        if ($LASTEXITCODE -ne 0) { Write-Error "CRT uretilemedi: $baseName"; continue }

        # PEM (Linux-friendly): cert + key (ASCII)
        Get-Content $crtPath, $keyPath | Out-File -FilePath $pemPath -Encoding ascii

        # PFX (Windows-friendly): cert + key + chain (same env password)
        & "$openssl" pkcs12 -export `
            -out $pfxPath `
            -inkey $keyPath `
            -in $crtPath `
            -certfile $caCrt `
            -passout pass:$pass
        if ($LASTEXITCODE -ne 0) { Write-Error "PFX uretilemedi: $baseName"; continue }

        # ---- SeaweedFS compatibility output (public.crt/private.key) ----
        if ($svc -eq "seaweedfs") {
            $swfsDir = Join-Path $sslDir "seaweedfs-$env"
            if (!(Test-Path $swfsDir)) {
                New-Item -ItemType Directory -Force -Path $swfsDir | Out-Null
            }

            Copy-Item $crtPath (Join-Path $swfsDir "public.crt") -Force
            Copy-Item $keyPath (Join-Path $swfsDir "private.key") -Force
            Copy-Item $caCrt   (Join-Path $swfsDir "ca.crt") -Force
        }

        # Cleanup temp CSR/conf only
        Remove-Item $csrPath, $tmpConf -ErrorAction SilentlyContinue
    }

    # 2) Server-only services — serverAuth only, no IP SANs needed
    foreach ($svc in $serverOnlyServices) {

        $cn = "$svc.$env.smp"
        $baseName = "$svc.$env.smp"

        $keyPath  = Join-Path $sslDir "$baseName.key"
        $csrPath  = Join-Path $sslDir "$baseName.csr"
        $crtPath  = Join-Path $sslDir "$baseName.crt"
        $pemPath  = Join-Path $sslDir "$baseName.pem"
        $pfxPath  = Join-Path $sslDir "$baseName.pfx"
        $tmpConf  = Join-Path $sslDir "$baseName.conf"

        $sans = New-SanList -svcShortName $svc -envName $env
        $confContent = New-OpenSslConf -cn $cn -sanDns $sans -ekuMode "server"

        $confContent | Set-Content -Path $tmpConf -Encoding ascii

        Write-Host "  [$svc] serverAuth only"

        # CSR + KEY
        & "$openssl" req -new -nodes -newkey rsa:2048 `
            -keyout $keyPath `
            -out $csrPath `
            -config $tmpConf
        if ($LASTEXITCODE -ne 0) { Write-Error "CSR uretilemedi: $baseName"; continue }

        # CRT signed by CA
        & "$openssl" x509 -req -sha256 -days $days `
            -in $csrPath `
            -CA $caCrt `
            -CAkey $caKey `
            -CAcreateserial `
            -out $crtPath `
            -extensions v3_req `
            -extfile $tmpConf
        if ($LASTEXITCODE -ne 0) { Write-Error "CRT uretilemedi: $baseName"; continue }

        # PEM (Linux-friendly): cert + key (ASCII)
        Get-Content $crtPath, $keyPath | Out-File -FilePath $pemPath -Encoding ascii

        # PFX (Windows-friendly): cert + key + chain (same env password)
        & "$openssl" pkcs12 -export `
            -out $pfxPath `
            -inkey $keyPath `
            -in $crtPath `
            -certfile $caCrt `
            -passout pass:$pass
        if ($LASTEXITCODE -ne 0) { Write-Error "PFX uretilemedi: $baseName"; continue }

        # Cleanup temp CSR/conf only
        Remove-Item $csrPath, $tmpConf -ErrorAction SilentlyContinue
    }

    # 3) Client-mode certs (e.g., elasticsearch-client)
    foreach ($svc in $clientCertServices) {

        $cn = "$svc.$env.smp"
        $baseName = "$svc.$env.smp"

        $keyPath  = Join-Path $sslDir "$baseName.key"
        $csrPath  = Join-Path $sslDir "$baseName.csr"
        $crtPath  = Join-Path $sslDir "$baseName.crt"
        $pemPath  = Join-Path $sslDir "$baseName.pem"
        $pfxPath  = Join-Path $sslDir "$baseName.pfx"
        $tmpConf  = Join-Path $sslDir "$baseName.conf"

        $sans = @($cn)
        $confContent = New-OpenSslConf -cn $cn -sanDns $sans -ekuMode "client"
        $confContent | Set-Content -Path $tmpConf -Encoding ascii

        Write-Host "  [$svc] clientAuth only"

        & "$openssl" req -new -nodes -newkey rsa:2048 `
            -keyout $keyPath `
            -out $csrPath `
            -config $tmpConf
        if ($LASTEXITCODE -ne 0) { Write-Error "CSR uretilemedi: $baseName"; continue }

        & "$openssl" x509 -req -sha256 -days $days `
            -in $csrPath `
            -CA $caCrt `
            -CAkey $caKey `
            -CAcreateserial `
            -out $crtPath `
            -extensions v3_req `
            -extfile $tmpConf
        if ($LASTEXITCODE -ne 0) { Write-Error "CRT uretilemedi: $baseName"; continue }

        Get-Content $crtPath, $keyPath | Out-File -FilePath $pemPath -Encoding ascii

        & "$openssl" pkcs12 -export `
            -out $pfxPath `
            -inkey $keyPath `
            -in $crtPath `
            -certfile $caCrt `
            -passout pass:$pass
        if ($LASTEXITCODE -ne 0) { Write-Error "PFX uretilemedi: $baseName"; continue }

        Remove-Item $csrPath, $tmpConf -ErrorAction SilentlyContinue
    }
}

Write-Host "`nSertifika uretimi tamamlandi: $sslDir"
Get-ChildItem $sslDir -Include *.pfx, *.pem, *.crt, *.key, ca.crt -Recurse | Sort-Object FullName
