# Customer-Provided Data Layer TLS Entegrasyonu

Bu dokuman, müşterinin kendi veri katmanı altyapısını (Redis, PostgreSQL, MongoDB, SQL Server, Oracle, RabbitMQ, Dragonfly) getirdiği senaryolarda TLS sertifika yönetimini açıklar.

## Genel Bakis

SMP platformu veri katmani ile TLS uzerinden iletisim kurar. Iki senaryo vardir:

| Senaryo | Ansible | K8s Secret | Aciklama |
|---------|---------|------------|----------|
| **SmartMessage kurulumu** | Roller ile kurulum + sertifika dagitimi | SmartMessage CA | Tum kontrol bizde |
| **Musteri-provided** | Kullanilmaz | Musteri CA | Musteri kendi altyapisini yonetiyor |

## Arsitektur

```
┌─────────────────────────────────────────────────────┐
│  Kubernetes Cluster                                  │
│                                                      │
│  ┌──────────────┐    TLS     ┌───────────────────┐  │
│  │  SMP Pod      │──────────►│  Data Layer       │  │
│  │               │           │  (Redis/PG/Mongo) │  │
│  │  /etc/ssl/    │           │                   │  │
│  │   ca.crt ◄────┤           └───────────────────┘  │
│  └──────────────┘  K8s Secret mount                  │
│        ▲                                             │
│        │                                             │
│  ┌─────┴──────┐                                      │
│  │ xxx-crt-   │                                      │
│  │ secret     │                                      │
│  │ (ca.crt)   │                                      │
│  └────────────┘                                      │
└─────────────────────────────────────────────────────┘
```

**Onemli:** SMP pod'lari sadece **CA sertifikasina** (ca.crt) ihtiyac duyar. Server sertifikasi ve private key data layer tarafinda kalir.

## Desteklenen Data Layer'lar

| Servis | K8s Secret Adi | Secret Key | Helm Cert YAML |
|--------|---------------|------------|----------------|
| Redis | `redis-crt-secret` | `ca.crt` | `templates/crt/redis-crt.yaml` |
| RabbitMQ | `rbtmq-crt-secret` | `ca.crt` | `templates/crt/rbtmq-crt.yaml` |
| MongoDB | `mongo-crt-secret` | `ca.crt` | `templates/crt/mongo-crt.yaml` |
| PostgreSQL | `pgsql-crt-secret` | `ca.crt` | `templates/crt/pgsql-crt.yaml` |
| SQL Server | `mssql-crt-secret` | `ca.crt` | `templates/crt/mssql-crt.yaml` |
| Oracle | `oracle-crt-secret` | `ca.crt` | `templates/crt/oracle-crt.yaml` |
| Dragonfly | `dragonfly-crt-secret` | `ca.crt` | `templates/crt/dragonfly-crt.yaml` |
| Elasticsearch | `http_ca` | `ca.crt` | `templates/crt/http_ca.yaml` |

## Musteri-Provided Senaryo Adimlari

### 1. Musteriden CA Sertifikasi Alin

Musteriden asagidaki bilgileri isteyin:

- **CA sertifikasi** (PEM formatinda, `ca.crt`)
  - Eger PKCS#12 (.pfx/.p12) verdiyse: `openssl pkcs12 -in cert.pfx -cacerts -nokeys -out ca.crt`
  - Eger DER formatindaysa: `openssl x509 -inform DER -in cert.der -out ca.crt`
- **Connection string** veya host:port bilgisi
- **Kimlik bilgileri** (username/password)
- **TLS zorunlu mu?** (enforce vs prefer)

### 2. CA Sertifikasini Base64'e Cevirme

```bash
# PEM dosyasini base64'e cevir (Kubernetes Secret icin)
base64 -w 0 < musteri-ca.crt
```

### 3. K8s Secret YAML Guncelleme

Ilgili servisin cert YAML dosyasinda `ca.crt` degerini musteri CA'si ile degistirin:

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: pgsql-crt-secret    # Ornek: PostgreSQL
type: Opaque
data:
  ca.crt: <MUSTERI_CA_BASE64>
```

### 4. Dogrulama

```bash
# Secret'in dogru yuklendigini dogrulayin
kubectl get secret pgsql-crt-secret -o jsonpath='{.data.ca\.crt}' | base64 -d | openssl x509 -text -noout

# Pod icinden baglanti testi
kubectl exec -it <smp-pod> -- openssl s_client -connect <data-layer-host>:<port> -CAfile /etc/ssl/ca.crt
```

## Ozel Durumlar

### Birden Fazla CA (Chain)

Musteri intermediate CA kullaniyorsa, tum chain'i tek dosyada birlestirin:

```bash
cat intermediate-ca.crt root-ca.crt > ca-chain.crt
base64 -w 0 < ca-chain.crt
```

### Self-Signed Sertifika

Musteri self-signed sertifika kullaniyorsa, server sertifikasinin kendisi CA olarak kullanilir:

```bash
# Server sertifikasini CA olarak kullanin
base64 -w 0 < server-cert.crt
```

### Farkli CA per Servis

Her servis icin farkli CA kullanilabilir. Her Secret bagimsizdir:

- Redis: SmartMessage CA
- PostgreSQL: Musteri CA
- MongoDB: Baska musteri CA

Bu durumda sadece ilgili Secret YAML'i degistirin, digerlerine dokunmayin.

### TLS Devre Disi (Onerilen Degil)

Musteri TLS istemiyorsa:
1. Connection string'den SSL parametrelerini kaldirin
2. Secret YAML'i bos birakin veya silmeyin (pod mount hatasi verebilir)
3. Vault'taki connection config'de `sslmode=disable` veya `ssl=false` ayarlayin

## Checklist: Musteri Data Layer Entegrasyonu

- [ ] Musteri CA sertifikasi PEM formatinda alindi
- [ ] Sertifika gecerliligi kontrol edildi (`openssl x509 -enddate -noout -in ca.crt`)
- [ ] Base64 encode yapildi
- [ ] Ilgili K8s Secret YAML guncellendi
- [ ] Helm deploy / ArgoCD sync yapildi
- [ ] Pod'lardan baglanti testi gecti
- [ ] Connection string Vault'ta guncellendi
- [ ] Sertifika son kullanma tarihi takibe alindi (monitoring/alerting)

## Sertifika Yenileme

Musteri CA sertifikasi yenilendiginde:
1. Yeni CA'yi alin
2. Base64 encode edin
3. Secret YAML'i guncelleyin
4. `kubectl apply` veya ArgoCD sync
5. Pod'lari restart edin (Secret degisikligi otomatik pick up olmaz, pod restart gerekir)

## Sorun Giderme

| Hata | Olasi Neden | Cozum |
|------|-------------|-------|
| `certificate verify failed` | Yanlis CA veya eksik chain | CA chain'i kontrol edin |
| `unable to get local issuer certificate` | Intermediate CA eksik | Full chain kullanin |
| `certificate has expired` | CA suresi dolmus | Musteriden yeni CA isteyin |
| `connection refused` | TLS portu yanlis | Musteri ile port dogrulayin |
| `SSL_CTX_use_certificate` | Formatinda sorun (DER vs PEM) | PEM'e cevirin |
