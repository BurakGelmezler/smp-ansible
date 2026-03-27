# ==============================
# SmartMessage TLS Generator v2
# - env: prod + non-prod
# - SAN: K8s + OpenShift service DNS patterns + custom fqdn
# - Outputs: BOTH .pem (Linux) AND .pfx (Windows) for all services
# - ES: server + client certs with correct EKU
# - Fixes: ASCII config encoding, keeps CA serial, better extensions
# - MinIO: also writes public.crt/private.key into minio-<env> folder
# ==============================

$sslDir   = "C:\opt\smart-tls"
$openssl  = "C:\Program Files\OpenSSL-Win64\bin\openssl.exe"

if (!(Test-Path $sslDir)) { New-Item -ItemType Directory -Force -Path $sslDir | Out-Null }
if (!(Test-Path $openssl)) {
    Write-Error "❌ OpenSSL bulunamadı. https://slproweb.com/products/Win32OpenSSL.html adresinden yükleyin"
    exit 1
}

# ------------------------------
# Configurable SAN context
# ------------------------------
# K8s + OpenShift service DNS: <svc>, <svc>.<ns>, <svc>.<ns>.svc, <svc>.<ns>.svc.<clusterDomain>
# Add as many namespaces / cluster domains as you need.
$namespaces     = @("smp")            # e.g. @("smp","smp-prod","shared")
$clusterDomains = @("cluster.local")  # e.g. @("cluster.local","mycompany.local")

# Optional: external ingress/route hostnames you KNOW will be used (leave empty if you terminate TLS elsewhere)
# Example:
# $extraHostsByService = @{
#   "identity" = @("identity.apps.ocp.mycorp.local", "identity.k8s.mycorp.local")
# }
$extraHostsByService = @{}

function New-SanList {
    param(
        [Parameter(Mandatory=$true)][string] $svcShortName,
        [Parameter(Mandatory=$true)][string] $envName
    )

    $sans = New-Object System.Collections.Generic.List[string]

    # 1) Your existing pattern (keeps backward compatibility)
    $sans.Add("$svcShortName.$envName.smp") | Out-Null

    # 2) K8s/OpenShift service DNS patterns
    #    - <svc> (only valid if client is in same namespace; harmless to include)
    $sans.Add("$svcShortName") | Out-Null

    foreach ($ns in $namespaces) {
        $sans.Add("$svcShortName.$ns") | Out-Null
        $sans.Add("$svcShortName.$ns.svc") | Out-Null
        foreach ($cd in $clusterDomains) {
            $sans.Add("$svcShortName.$ns.svc.$cd") | Out-Null
        }
    }

    # 3) Optional known external hosts
    if ($extraHostsByService.ContainsKey($svcShortName)) {
        foreach ($h in $extraHostsByService[$svcShortName]) {
            if (![string]::IsNullOrWhiteSpace($h)) { $sans.Add($h) | Out-Null }
        }
    }

    # de-dup
    return $sans | Select-Object -Unique
}

function New-OpenSslConf {
    param(
        [Parameter(Mandatory=$true)][string] $cn,
        [Parameter(Mandatory=$true)][string[]] $sanDns,
        [Parameter(Mandatory=$true)][ValidateSet("server","client")][string] $ekuMode
    )

    $eku = if ($ekuMode -eq "client") { "clientAuth" } else { "serverAuth" }

    # Build alt_names section
    $altLines = New-Object System.Text.StringBuilder
    for ($i=0; $i -lt $sanDns.Length; $i++) {
        $n = $i + 1
        [void]$altLines.AppendLine("DNS.$n = $($sanDns[$i])")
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
# ------------------------------
$caKey = Join-Path $sslDir "ca.key"
$caCrt = Join-Path $sslDir "ca.crt"
$caSrl = Join-Path $sslDir "ca.srl"

if (!(Test-Path $caKey) -or !(Test-Path $caCrt)) {
    Write-Host "ℹ️ Root CA üretilecek..."
    & "$openssl" req -x509 -new -nodes -sha256 -days 3650 `
        -subj "/CN=SmartMessage Root CA" `
        -newkey rsa:2048 `
        -keyout "$caKey" `
        -out "$caCrt"
    if ($LASTEXITCODE -ne 0) { Write-Error "❌ Root CA üretilemedi"; exit 1 }
} else {
    Write-Host "✅ Root CA mevcut, tekrar üretmiyorum."
}

# ------------------------------
# Environments + passwords
# ------------------------------
$matrix = @(
    @{ Env="sandbox"; Days=1825; Password="mvoK1e8klh34t9biSfDp" },
    @{ Env="prod";     Days=1825; Password="AQD6hOTjF20jM4QUfTTT" }
)

# Services
# - Base services (server certs)
$services = @("redis", "mongo", "rabbit", "identity", "kestrel", "smtp", "elasticsearch", "minio")

# - ES client cert (clientAuth EKU)
$clientCertServices = @("elasticsearch-client")

foreach ($entry in $matrix) {
    $env  = $entry.Env
    $days = $entry.Days
    $pass = $entry.Password

    Write-Host "`n==== ENV: $env ===="

    # 1) Server-mode certs
    foreach ($svc in $services) {

        $cn = "$svc.$env.smp"   # keeps your naming
        $baseName = "$svc.$env.smp"

        $keyPath  = Join-Path $sslDir "$baseName.key"
        $csrPath  = Join-Path $sslDir "$baseName.csr"
        $crtPath  = Join-Path $sslDir "$baseName.crt"
        $pemPath  = Join-Path $sslDir "$baseName.pem"
        $pfxPath  = Join-Path $sslDir "$baseName.pfx"
        $tmpConf  = Join-Path $sslDir "$baseName.conf"

        $sans = New-SanList -svcShortName $svc -envName $env
        $confContent = New-OpenSslConf -cn $cn -sanDns $sans -ekuMode "server"

        # IMPORTANT: OpenSSL conf ASCII (PowerShell 5.1 UTF-16 pitfall)
        $confContent | Set-Content -Path $tmpConf -Encoding ascii

        # CSR + KEY
        & "$openssl" req -new -nodes -newkey rsa:2048 `
            -keyout $keyPath `
            -out $csrPath `
            -config $tmpConf
        if ($LASTEXITCODE -ne 0) { Write-Error "❌ CSR üretilemedi: $baseName"; continue }

        # CRT signed by CA
        & "$openssl" x509 -req -sha256 -days $days `
            -in $csrPath `
            -CA $caCrt `
            -CAkey $caKey `
            -CAcreateserial `
            -out $crtPath `
            -extensions v3_req `
            -extfile $tmpConf
        if ($LASTEXITCODE -ne 0) { Write-Error "❌ CRT üretilemedi: $baseName"; continue }

        # PEM (Linux-friendly): cert + key (ASCII)
        Get-Content $crtPath, $keyPath | Out-File -FilePath $pemPath -Encoding ascii

        # PFX (Windows-friendly): cert + key + chain (same env password)
        & "$openssl" pkcs12 -export `
            -out $pfxPath `
            -inkey $keyPath `
            -in $crtPath `
            -certfile $caCrt `
            -passout pass:$pass
        if ($LASTEXITCODE -ne 0) { Write-Error "❌ PFX üretilemedi: $baseName"; continue }

        # ---- MinIO compatibility output (public.crt/private.key) ----
        if ($svc -eq "minio") {
            $minioDir = Join-Path $sslDir "minio-$env"
            if (!(Test-Path $minioDir)) {
                New-Item -ItemType Directory -Force -Path $minioDir | Out-Null
            }

            Copy-Item $crtPath (Join-Path $minioDir "public.crt") -Force
            Copy-Item $keyPath (Join-Path $minioDir "private.key") -Force
            Copy-Item $caCrt   (Join-Path $minioDir "ca.crt") -Force
        }

        # Cleanup temp CSR/conf only (DON'T delete ca.srl; keep serial continuity)
        Remove-Item $csrPath, $tmpConf -ErrorAction SilentlyContinue
    }

    # 2) Client-mode certs (e.g., elasticsearch-client)
    foreach ($svc in $clientCertServices) {

        $cn = "$svc.$env.smp"
        $baseName = "$svc.$env.smp"

        $keyPath  = Join-Path $sslDir "$baseName.key"
        $csrPath  = Join-Path $sslDir "$baseName.csr"
        $crtPath  = Join-Path $sslDir "$baseName.crt"
        $pemPath  = Join-Path $sslDir "$baseName.pem"
        $pfxPath  = Join-Path $sslDir "$baseName.pfx"
        $tmpConf  = Join-Path $sslDir "$baseName.conf"

        # For client cert SAN: not strictly required, but harmless.
        $sans = @($cn)
        $confContent = New-OpenSslConf -cn $cn -sanDns $sans -ekuMode "client"
        $confContent | Set-Content -Path $tmpConf -Encoding ascii

        & "$openssl" req -new -nodes -newkey rsa:2048 `
            -keyout $keyPath `
            -out $csrPath `
            -config $tmpConf
        if ($LASTEXITCODE -ne 0) { Write-Error "❌ CSR üretilemedi: $baseName"; continue }

        & "$openssl" x509 -req -sha256 -days $days `
            -in $csrPath `
            -CA $caCrt `
            -CAkey $caKey `
            -CAcreateserial `
            -out $crtPath `
            -extensions v3_req `
            -extfile $tmpConf
        if ($LASTEXITCODE -ne 0) { Write-Error "❌ CRT üretilemedi: $baseName"; continue }

        Get-Content $crtPath, $keyPath | Out-File -FilePath $pemPath -Encoding ascii

        & "$openssl" pkcs12 -export `
            -out $pfxPath `
            -inkey $keyPath `
            -in $crtPath `
            -certfile $caCrt `
            -passout pass:$pass
        if ($LASTEXITCODE -ne 0) { Write-Error "❌ PFX üretilemedi: $baseName"; continue }

        Remove-Item $csrPath, $tmpConf -ErrorAction SilentlyContinue
    }
}

Write-Host "`n✅ Sertifika üretimi tamamlandı: $sslDir"
Get-ChildItem $sslDir -Include *.pfx, *.pem, *.crt, *.key, ca.crt -Recurse | Sort-Object FullName