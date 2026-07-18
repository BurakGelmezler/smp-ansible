const fs = require("fs");
const { Document, Packer, Paragraph, TextRun, Table, TableRow, TableCell,
  AlignmentType, BorderStyle, WidthType, ShadingType, Footer, PageNumber, PageOrientation } = require("docx");

const CW = 9026, C1 = 5500, C2 = 3526;
const bd = { style: BorderStyle.SINGLE, size: 1, color: "BFBFBF" };
const borders = { top: bd, bottom: bd, left: bd, right: bd };
const HEAD = "1F4E79", ZEBRA = "EEF3F8", WARN = "FBE9E7", INFO = "E8F0FE";

function cell(text, w, opts = {}) {
  return new TableCell({ borders, width: { size: w, type: WidthType.DXA },
    shading: opts.fill ? { fill: opts.fill, type: ShadingType.CLEAR } : undefined,
    margins: { top: 58, bottom: 58, left: 100, right: 100 },
    children: [new Paragraph({ alignment: opts.center ? AlignmentType.CENTER : AlignmentType.LEFT,
      children: [new TextRun({ text, bold: opts.bold, color: opts.color || (opts.fill === HEAD ? "FFFFFF" : "000000"), size: opts.size || 18 })] })] });
}
function section(title, rows) {
  return new Table({ width: { size: CW, type: WidthType.DXA }, columnWidths: [C1, C2],
    rows: [
      new TableRow({ tableHeader: true, children: [ new TableCell({ borders, width: { size: CW, type: WidthType.DXA }, columnSpan: 2,
        shading: { fill: HEAD, type: ShadingType.CLEAR }, margins: { top: 78, bottom: 78, left: 110, right: 110 },
        children: [new Paragraph({ children: [new TextRun({ text: title, bold: true, color: "FFFFFF", size: 21 })] })] }) ]}),
      new TableRow({ children: [ cell("Gereksinim / Soru", C1, { bold: true, fill: "D9E2EC" }), cell("Müşteri Yanıtı / Onay", C2, { bold: true, fill: "D9E2EC" }) ]}),
      ...rows.map((r, i) => new TableRow({ children: [ cell(r[0], C1, { fill: r[2]||(i%2?ZEBRA:"FFFFFF") }), cell(r[1]||"", C2, { fill: r[2]||(i%2?ZEBRA:"FFFFFF"), color: "808080" }) ] })) ] });
}
const sp = (a=130) => new Paragraph({ spacing: { after: a }, children: [] });
const titleP = (t,sz=30) => new Paragraph({ spacing:{after:80}, children:[new TextRun({text:t,bold:true,color:"1F4E79",size:sz})] });

const LW = 14962, MX = [1000, 3900, 4500, 2200, 3362];
const mc = (t,w,o={}) => new TableCell({ borders, width:{size:w,type:WidthType.DXA}, shading:o.fill?{fill:o.fill,type:ShadingType.CLEAR}:undefined, margins:{top:55,bottom:55,left:90,right:90},
  children:[new Paragraph({alignment:o.center?AlignmentType.CENTER:AlignmentType.LEFT,children:[new TextRun({text:t,bold:o.bold,color:o.fill===HEAD?"FFFFFF":"000000",size:17})]})] });
const mrow = (c,i) => new TableRow({ tableHeader:i<0, children:c.map((t,j)=>mc(t,MX[j],{fill:i<0?"D9E2EC":(i%2?ZEBRA:"FFFFFF"),bold:i<0,center:j===0||j===3})) });
const matrix = new Table({ width:{size:LW,type:WidthType.DXA}, columnWidths:MX, rows:[
  new TableRow({children:[new TableCell({borders,width:{size:LW,type:WidthType.DXA},columnSpan:5,shading:{fill:HEAD,type:ShadingType.CLEAR},margins:{top:80,bottom:80,left:110,right:110},children:[new Paragraph({children:[new TextRun({text:"EK A — Ağ Erişim Matrisi (Source → Destination → Port) · Tek Seferde Talep/Onay",bold:true,color:"FFFFFF",size:20})]})]})]}),
  mrow(["#","Kaynak (Source)","Hedef (Destination)","Port (TCP)","Amaç"],-1),
  mrow(["1","Cluster worker node'lar + data-layer/nginx VM'leri","ghcr.io, pkg-containers.githubusercontent.com","443","Online kurulum — image/artefakt çekme (egress). VM'ler de oras ile artefakt çeker; sadece cluster YETMEZ"],0),
  mrow(["2","Cluster worker node'lar","Redis VM'leri (host'lar müşteriden)","6379, 6380, 26379","App → Redis (+TLS +sentinel)"],1),
  mrow(["3","Cluster worker node'lar","RabbitMQ VM'leri (host'lar müşteriden)","5672, 15672","App → RabbitMQ (AMQP+mgmt)"],2),
  mrow(["4","Cluster worker node'lar","MongoDB VM'leri (host'lar müşteriden)","27017","App → MongoDB"],3),
  mrow(["5","Cluster worker node'lar","SQL (PostgreSQL / Oracle / MSSQL host'ları)","5432 / 1521 / 1433","App → veritabanı (PostgreSQL = ürün ana DB'si; Oracle/MSSQL müşteriye göre)"],4),
  mrow(["6","Data-layer VM'leri + nginx/APIGW","Secret store (Vault: K8s worker node'ları / Conjur: appliance)","30820 (Vault NodePort) / 443 (Conjur)","vault-agent / secret-agent → secret store (TLS cert injection). Vault NodePort her worker'da; FW VM→worker-node:30820"],5),
  mrow(["7","nginx API Gateway VM'leri (Migros: MIAZRSMP01/02 = 10.33.44.10/11)","AKS ingress LB (10.33.45.11)","443 (re-encrypt)","nginx → cluster ingress (Host-routing; re-encrypt, verify off). Azure'da HA = Azure Standard LB (L4), keepalived DEĞİL"],6),
  mrow(["8","SMP kurulum kaynağı (bastion / SRE pod / VPN)","Data-layer + nginx VM'leri","22","Otomasyon SSH (ansible/Claude — kurulum/bakım)"],7),
  mrow(["9","SMP kurulum kaynağı","Kubernetes API (kubeconfig)","6443","Otomasyon — kubectl/helm/ArgoCD"],8),
  mrow(["10","Cluster pod / node","DNS sunucu","53 (TCP+UDP)","İsim çözümleme (DB FQDN)"],9),
  mrow(["11","Cluster + tüm VM'ler","NTP sunucu (veya Azure Hyper-V PTP /dev/ptp0)","123 (UDP)","Zaman senkronizasyonu (TLS/cert kritik). Azure VM'de UDP/123 bloklu ise PTP host-clock kullanılır (ağsız)"],10),
  mrow(["12","Worker'lar (bounce analiz)","Bounce mailbox (IMAP / POP3)","143/993 · 110/995","Bounce/NDR e-postalarını okuma → deliverability"],11),
  mrow(["13","Data-layer VM'leri (kendi aralarında)","Aynı küme VM'leri","6379/26379 · 4369/5672/25672 · 27017","Replication / cluster (teyit)"],12),
  mrow(["14","Cluster (Vault pod'ları)","AWS KMS endpoint (kms.<region>.amazonaws.com)","443","Vault auto-unseal (AWS KMS seal) — yoksa Vault manuel unseal"],13),
  mrow(["15","Cluster (ClamAV pod / freshclam)","ClamAV imza mirror (database.clamav.net + CDN)","443","Günlük virüs imza güncellemesi (freshclam egress) — yoksa antivirüs güncellenmez"],14),
  mrow(["16","AKS worker node'lar (Migros: 10.33.45.0/25)","github.com, codeload.github.com","443","ArgoCD (GitOps) → smp-helm git deposu clone. Sadece ghcr YETMEZ (imaj ≠ git repo). Yoksa GitOps çalışmaz (manuel helm ile kurulur)"],15),
  mrow(["17","Internet (son kullanıcı)","Azure Standard LB → nginx VM'leri (10.33.44.10/11)","80, 443","Public giriş: Azure Std LB (L4) + public static frontend IP; DNS smp-*.migrosduyuru.com → LB. Health-probe kaynağı 168.63.129.16 backend'e izinli olmalı"],16),
  mrow(["18","Cluster worker node'lar + nginx","SeaweedFS VM'leri (YENİ — müşteri sağlar, SMP ansible storage.yml ile kurar)","8333, 8888, 8080, 9333","App/CDN → SeaweedFS (S3 / filer / volume / master). Object storage + content-CDN. K8s DIŞI dedicated VM (redis/rabbit/mongo gibi)"],17),
  mrow(["19","Cluster worker node'lar (datapipelines)","Spark VM'leri (YENİ — müşteri sağlar, SMP ansible bigdata.yml ile kurar)","7077, 7078","App → Spark (master / worker). Archive/CDP/datapipelines batch. K8s DIŞI dedicated VM"],18),
  mrow(["20","SMP kurulum kaynağı (bastion / SRE / VPN)","SeaweedFS + Spark VM'leri","22","Otomasyon SSH (ansible — storage.yml / bigdata.yml kurulum + bakım)"],19),
  mrow(["21","AKS (Prometheus / smp-observability)","Tüm VM'ler (node_exporter) · nginx VM (nginx_exporter) · data-layer VM'leri (redis/rabbit/mongo exporter)","9100 · 9113 · 9121 / 15692 / 9216","Küme-içi Prometheus → VM exporter scrape (metrik). Kapalıysa VM metrikleri Grafana'da görünmez"],20),
  mrow(["22","AKS worker node'lar (CDP / datapipelines)","data.gdeltproject.org","80","GDELT olay verisi indirme (http://data.gdeltproject.org/events/YYYYMMDD.export.CSV.zip) — CDP feed. Datapipelines aktifleşince gerekir"],21),
  mrow(["23","AKS worker node'lar (Vault pod)","AWS KMS (kms.<bölge>.amazonaws.com)","443","Vault auto-unseal (awskms seal). Şu an KMS yok → geçici Shamir (manuel unseal, her restart'ta müdahale); açılınca KMS'e geçilir. Bölge SmartMessage iletir"],22),
]});

const doc = new Document({
  styles: { default: { document: { run: { font: "Arial", size: 19 } } } },
  sections: [
   { properties: { page: { size: { width: 11906, height: 16838 }, margin: { top: 1040, right: 1440, bottom: 1040, left: 1440 } } },
     footers: { default: new Footer({ children: [new Paragraph({ alignment: AlignmentType.CENTER,
       children: [ new TextRun({ text: "SmartMessage — Gizli · Kurulum Öncesi Müşteri Formu · Sayfa ", size: 16, color: "808080" }), new TextRun({ children: [PageNumber.CURRENT], size: 16, color: "808080" }) ] })] }) },
     children: [
       titleP("SmartMessage Platform — Kurulum Öncesi Bilgi ve Erişim Formu"),
       new Paragraph({ spacing:{after:60}, children:[new TextRun({text:"(Müşteri tarafından doldurulup geri iletilecektir)",italics:true,color:"595959",size:19})] }),
       new Paragraph({ spacing:{after:80}, children:[new TextRun({text:"Sorunsuz ve hızlı uzaktan kurulum için aşağıdaki bilgilerin ve erişimlerin kurulum başlamadan önce hazır edilmesi gerekir. Lütfen her satırı doldurun/onaylayın.",size:19})] }),
       new Table({ width:{size:CW,type:WidthType.DXA}, columnWidths:[CW], rows:[ new TableRow({ children:[ new TableCell({ borders:{top:{style:BorderStyle.SINGLE,size:1,color:"E57373"},bottom:{style:BorderStyle.SINGLE,size:1,color:"E57373"},left:{style:BorderStyle.SINGLE,size:18,color:"E57373"},right:{style:BorderStyle.SINGLE,size:1,color:"E57373"}}, width:{size:CW,type:WidthType.DXA}, shading:{fill:WARN,type:ShadingType.CLEAR}, margins:{top:90,bottom:90,left:140,right:120},
         children:[ new Paragraph({ children:[ new TextRun({text:"AMAÇ — OTOMASYON: ",bold:true,size:19,color:"B71C1C"}), new TextRun({text:"Kurulum SmartMessage ekibi tarafından uzaktan, ansible/otomasyon ile yapılacaktır. Bu nedenle tüm erişimler PROGRAMATİK olmalıdır: VM'ler için SSH (bastion/ProxyJump veya direkt) + SSH key, cluster için kubectl/kubeconfig. Sadece GUI/RDP/PAM-PSM (ör. PuTTY) erişimi otomasyonu engeller — YETERSİZDİR.",size:19}) ] }) ] }) ]}) ]}),
       sp(150),

       section("1. Kurulum Modu + Image Erişimi", [
         ["Kurulum modu seçilmeli:", "☐ Online   ☐ Offline"],
         ["ONLINE ise: ghcr.io + pkg-containers.githubusercontent.com → HTTPS/443 egress açık mı? (EK A #1) — İSTİSNASIZ TÜM data-layer VM'lerinde, tek tek doğrulayın. Migros'ta 11 VM'in 9'unda açıktı, SeaweedFS+Spark VM'lerinde kapalıydı → o ikisine exporter kurulamadı. UYARI: github.com açık olması YETMEZ — release indirmeleri release-assets.githubusercontent.com'a yönlenir; SMP bu yüzden binary'leri ghcr artifact mirror'ından çeker (use_internal_mirror=true).", "☐ Evet (tüm VM'ler)   ☐ Açılacak", WARN],
         ["OFFLINE ise: müşteri container registry adresi + pull-secret (tüm SMP image'ları buraya mirror'lanır)", ""],
         ["VM/Data-layer İŞLETİM SİSTEMİ + minor sürüm + EUS/sabitlenmiş mi? SMP-yönetimli VM'lerde HEDEF: RHEL 9.4 EUS (Extended Update Support; openssl 3.0.7). SMP vendored RPM'leri belirli OS minor için derlenir (el9_x → openssl/glibc/erlang bağımlı); EUS-pinned eski minor'da core-lib uyuşmazlığı çıkar (newer paket EUS'u bozar) → ya newer-paket izni ya OS-uyumlu derleme/source-build gerekir. OS minor'u baştan bildirin.", "RHEL 9.4 EUS (openssl 3.0.7)", INFO]]), sp(),

       section("2. Otomasyon Erişimi (KRİTİK — kurulumun yapılabilmesi için)", [
         ["VM'lere SSH erişimi NASIL? → otomasyon kaynağından (bastion/SRE pod/VPN) data-layer + nginx VM'lerine SSH (EK A #8). Bastion ise ProxyJump destekli olmalı.", "☐ Bastion-SSH   ☐ Direkt SSH"],
         ["sudo (root) yetkili servis hesabı + SSH private key (ansible için — parola değil key tercih)", ""],
         ["KİMLİK TESLİM + TEST: hesap açıldıktan sonra otomasyon kaynağından GERÇEK bir bağlantı testi yapılmalı (ansible -m ping). Yalnız 'açıldı' bilgisi yetmez — Migros'ta erişim aylarca açıktı ama envanterdeki kullanıcı alanı doldurulmadığı için hiçbir otomasyon çalıştırılamadı, fark edilmedi.", "☐ Test edildi", WARN],
         ["Cluster yönetimi: kubectl / kubeconfig (veya AAD/OIDC) — Kubernetes API 6443 erişimi (EK A #9)", "☐ Verilecek"],
         ["API Gateway / nginx VM'leri için SSH + KİMLİK (data-layer'dan AYRI olabilir): otomasyon kaynağı → nginx VM SSH (EK A #8) + nginx-özel servis hesabı/key. Sık sorun: data-layer SSH cred'i nginx'te GEÇMEZ → ayrı talep edin.", "", WARN],
         ["NOT: CyberArk PSM / RDP / PuTTY tek başına YETERSİZ (GUI, otomatize edilemez).", "☐ Anlaşıldı", WARN]]), sp(),

       section("3. Secret / Sertifika Yönetimi", [
         ["Kullanılacak secret yönetimi hangisi?", "☐ HashiCorp Vault   ☐ CyberArk Conjur (+summon)   ☐ Diğer"],
         ["VAULT ise: SMP kendi Vault HA'sını cluster içine kurar — sadece kaynak (StorageClass) yeter.", "☐ Onay"],
         ["CONJUR ise: appliance adresi + master/follower, kurulum hesabı (host factory / API key), policy branch, TLS CA", ""],
         ["TLS sertifikaları (Kestrel/data-layer) kaynağı? (Vault PKI / Conjur / müşteri CA)", ""],
         ["VAULT auto-unseal (AWS KMS): SMP Vault'u AWS KMS seal ile otomatik unseal eder (pod restart sonrası elle müdahale gerekmez). GEREKLİ: (a) cluster → AWS KMS endpoint (kms.<region>.amazonaws.com:443) egress (EK A #14), (b) IAM erişim anahtarı (izin: kms:Encrypt, kms:Decrypt, kms:DescribeKey) + KMS key ARN/region. Sağlanmazsa Vault MANUEL unseal gerektirir → pod restart'larında HA dayanıksız.", "☐ Sağlanacak", WARN]]), sp(),

       section("4. GitOps / Cluster Platform", [
         ["ArgoCD — hangisi kullanılacak?", "☐ Müşterinin ArgoCD'si   ☐ SMP kendi ArgoCD'sini kurar"],
         ["(Müşteri ArgoCD ise) proje + repo erişimi + RBAC/SSO bilgisi", ""],
         ["Kubernetes dağıtımı + sürüm (AKS / RKE2 / OpenShift / vanilla) + CNI + Ingress controller", ""]]), sp(),

       section("5. Data-Layer VM'leri + Erişim + Kimlikler", [
         ["Redis — VM host/IP'leri + admin kullanıcı + şifre + sürüm", ""],
         ["RabbitMQ — VM host/IP'leri + admin kullanıcı + şifre + vhost + sürüm", ""],
         ["MongoDB — VM host/IP'leri + admin kullanıcı + şifre + replica set adı + sürüm (tek smartmessage DB)", ""],
         ["Worker node'lardan bu VM'lere TCP erişimi açık mı? — UYGULAMA portları (EK A #2-4)", "☐ Açık   ☐ Açılacak"],
         ["İZLEME portları da AYNI ANDA açılmalı: AKS → data-layer VM'leri TCP 9100 (node) · 9216 (mongodb) · 9121 (redis) · 15692 (rabbitmq prometheus plugin) — EK A #21. SIK KAÇIRILIR: uygulama portları açılıp izleme portları unutuluyor; exporter'lar VM'de çalışır ama Prometheus erişemez → Grafana data-layer dashboard'ları KALICI BOŞ kalır. Migros'ta tam bu oldu (15672 açıktı, 15692 kapalıydı — aynı host). Tek talepte birlikte isteyin.", "☐ Açılacak", WARN],
         ["Data-layer VM'lerinde HOST firewall (firewalld/ufw) kullanılıyor mu? SMP rolleri firewall_enabled=true iken port açmayı dener; daemon kapalıysa play HATA verir. Ağ seviyesinde firewall varsa firewall_enabled=false ayarlanır.", "☐ Host firewall AÇIK   ☐ KAPALI (ağ seviyesinde)"],
         ["Cluster'a tanımlı DNS search domain (DB host FQDN çözümü)", ""],
         ["SÜRÜM YÜKSELTME BİLDİRİMİ: müşteri data-layer sürümünü yükseltirse SMP'ye ÖNCEDEN bildirilmeli. Yükseltme, community plugin'leri eski sürüm dizininde bırakabilir. Migros'ta RabbitMQ 4.1.0 → 4.3.2 yükseltilmiş, delayed-message-exchange plugin'i taşınmamış, enabled_plugins onu listelemeye devam etmiş → HİÇBİR plugin enable edilemez hale gelmiş (prometheus dahil) ve x-delayed-message exchange tipi kullanılamaz olmuş.", "☐ Bildirilecek", WARN],
         ["NOT: Müşteri-yönetimli mevcut data-layer (kurulu Redis/Rabbit/Mongo) SMP tarafından YENİDEN KURULMAZ — SMP mevcut ürün/sürüme uyum sağlar (ör. Percona Server MongoDB vs community mongodb-org). Tam ÜRÜN + sürüm bildirimi şart (uyumluluk + cert/agent için).", "", INFO]]), sp(),

       section("6. Veritabanı (PostgreSQL / Oracle / MSSQL) — DBA Tarafından Hazırlanacak", [
         ["DB sunucu host/IP'leri + bağlantı (SID/SERVICE_NAME veya DB adı) + sürüm", ""],
         ["DBA OLUŞTURACAK — per-servis DB kullanıcıları/şemaları (her SMP SQL servisi için 1): campaign · common · content · identity · journey (+ kullanılırsa otp, storage)", "☐ Oluşturulacak", INFO],
         ["YETKİ SEVİYESİ (her kullanıcı KENDİ şemasında):  Oracle → CREATE SESSION, CREATE TABLE, CREATE INDEX, CREATE SEQUENCE, CREATE VIEW, CREATE PROCEDURE, CREATE TRIGGER, CREATE TYPE + tablespace UNLIMITED quota.  MSSQL → kendi DB'sinde db_owner (veya db_ddladmin + db_datareader + db_datawriter).", "☐ Verilecek", INFO],
         ["PAROLA POLİTİKASI (profile/login): PASSWORD_LIFE_TIME UNLIMITED + FAILED_LOGIN_ATTEMPTS UNLIMITED (yoksa hesaplar reconnect/expiry'de KİLİTLENİR → servisler arızalanır)", "☐ Evet   ☐ Ayarlanacak", WARN],
         ["DBA erişimi/iletişim: şema oluşturma + sürüm diff DDL'i (idempotent) uygulama + gerekirse ACCOUNT UNLOCK (DDL/DBA işleri tek nokta)", ""]]), sp(),

       section("7. Vault-Agent / Secret-Agent — Port Erişimi", [
         ["Data-layer VM'leri (Redis/Rabbit/Mongo/SQL) + nginx → secret store erişimi açılacak mı? (Vault = K8s worker node'larında NodePort 30820 / Conjur 443 — TLS cert injection; EK A #6)", "☐ Evet   ☐ Açılacak"],
         ["Secret store dışarıya nasıl expose edilecek? SMP Vault STANDARDI: her K8s worker node'unda NodePort 30820 (vault svc; LB/Ingress DEĞİL). Kesin worker node IP'leri tarafımızca iletilir; FW kuralı VM→worker-node:30820.", "", INFO]]), sp(),

       section("8. DNS + Wildcard SSL + API Gateway — TALİMAT", [
         ["Kurulum domaini — ZORUNLU.  Migros: migrosduyuru.com", "migrosduyuru.com"],
         ["OLUŞTURULACAK DNS A kayıtları: smp-api · smp-app · smp-r · smp-cdn .migrosduyuru.com → (hepsi) nginx API Gateway (Azure LB VIP). Gerçek DNS tanımlanana kadar test: AKS CoreDNS-custom + client /etc/hosts → 10.33.45.11 (AKS internal ingress LB; geçici).", "☐ Oluşturulacak"],
         ["SAĞLANACAK wildcard SSL sertifikası: *.migrosduyuru.com (müşteri sağlar; nginx API Gateway'de TLS terminasyonu). Mevcut apgw cert-upload akışı (Vault'a yükleme) korunur.", "☐ Sağlanacak"],
         ["nginx API Gateway INBOUND (internet/client → nginx) FW: TCP 80, 443 (web). + 25, 465, 587 (SMTP/submission/bounce) — SADECE mail/bounce kullanılıyorsa.", "☐ Açılacak", WARN],
         ["nginx OUTBOUND/internal FW: nginx → AKS ingress 10.33.45.11 : 80/443  ·  nginx → Vault NodePort 30820.", "☐ Açılacak", WARN],
         ["API Gateway VIP / HA modeli → nginx AZURE'A TAŞINIYOR (Migros yeni Azure VM'leri sağlayacak; VM IP/host = Azure'dan sağlanacak — TBD). ⚠ keepalived/VRRP Azure'da ÇALIŞMAZ (Azure gratuitous-ARP/L2 bloklar) → nginx HA Azure'da Azure Standard Load Balancer (L4 passthrough) ile, keepalived DEĞİL.", "[BEKLEMEDE / TBD] — Azure VM IP'leri Migros'tan gelecek", WARN]]), sp(),

       section("9. Storage + Cluster Kapasite + GPU", [
         ["Kullanılabilir StorageClass (managed-csi / azurefile / longhorn)", ""],
         ["SMP, SeaweedFS (object storage — content/CDN, BOL DİSK) + Spark (archive/CDP/datapipelines batch — ek CPU/RAM) servislerini K8s DIŞI ayrı dedicated VM'lere ansible ile kurar (redis/rabbit/mongo gibi; playbooks/storage.yml + playbooks/bigdata.yml). Müşteri bu 2 servis için AYRI VM sağlamalı (bkz EK A #18-20). Migros: TAMAMLANDI — SeaweedFS 10.34.9.119, Spark 10.34.9.120 kurulu ve canlı.", "[TAMAM] SeaweedFS + Spark VM'leri kuruldu", INFO],
         ["GPU node-pool VAR MI? (yoksa AI/LLM modülleri CPU'da çalışır)", "☐ Var   ☐ Yok (CPU)"],
         ["AI/LLM için büyük node hazır mı? (ollama ~24 GB RAM; ≥48-64 GB önerilir)", "☐ Evet   ☐ Yok"],
         ["KEDA + Prometheus Operator CRD'leri kurulu mu / kurma izni var mı?", "☐ Kurulu   ☐ İzin var"]]), sp(),

       section("10. Bounce Analizi + Operasyonel", [
         ["Bounce mailbox erişimi — host + kullanıcı + şifre (NDR/bounce e-postalarını okuyup raporlamak için)", ""],
         ["Bounce portları (worker'lar bu portlardan mailbox'a ÇIKABİLMELİ): IMAP 143 / 993(TLS)  ·  POP3 110 / 995(TLS) (EK A #12)", "☐ Açılacak", WARN],
         ["NTP / zaman senkronizasyonu (cluster + tüm VM'ler) — sunucu adresi (TLS/cert için kritik; EK A #11)", ""],
         ["SMP lisans anahtarı / lisans bilgisi", ""],
         ["Yedekleme stratejisi (DB / Vault snapshot) — mevcut mu, SMP mi alacak?", ""]]),
       new Paragraph({ spacing:{before:180}, children:[new TextRun({text:"Formu dolduran — Ad / Unvan / Tarih: ______________________________",size:19})] }),
     ] },
   { properties: { type: "nextPage", page: { size: { width: 11906, height: 16838, orientation: PageOrientation.LANDSCAPE }, margin: { top: 1080, right: 1440, bottom: 1080, left: 1440 } } },
     footers: { default: new Footer({ children: [new Paragraph({ alignment: AlignmentType.CENTER, children: [ new TextRun({ text: "SmartMessage — Gizli · EK A: Ağ Erişim Matrisi", size: 16, color: "808080" }) ] })] }) },
     children: [
       titleP("EK A — Ağ Erişim Matrisi"),
       new Paragraph({ spacing:{after:140}, children:[new TextRun({text:"Aşağıdaki kaynak→hedef→port kuralları kurulum (uzaktan otomasyon) için gereklidir; güvenlik/ağ ekibinden tek seferde talep/onay alınabilir. #8 ve #9 otomasyon (ansible/kubectl) erişimini sağlar — sadece GUI/PAM yetersizdir. Data-layer VM host/IP'leri müşteri tarafından doldurulur (Bölüm 5). SeaweedFS + Spark, K8s DIŞI ayrı dedicated VM'lere ansible ile kurulur (redis/rabbit/mongo gibi — EK A #18-20; müşteri VM sağlar). Secret store satırı (#6) seçilen çözüme göre değişir (Vault 8200 / Conjur 443).",size:18})] }),
       matrix,
     ] },
  ],
});
Packer.toBuffer(doc).then(b => { fs.writeFileSync("SMP-Kurulum-On-Gereksinimler.docx", b); console.log("yazıldı:", b.length, "byte"); });
