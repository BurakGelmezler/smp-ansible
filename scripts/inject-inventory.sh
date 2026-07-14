#!/usr/bin/env bash
# =============================================================================
# SmartMessage Ansible — Inventory Injector
# =============================================================================
# ⚠️  UYARI — LEGACY SCRIPT (2026-07-07):
#   Bu script ESKİ `inventory/<env>/` layout'una yazar. O ağaç kaldırıldı —
#   tüm ortamlar artık `customers/<env>/{data,k8s,apigateway}.yml` altında ve
#   elle bakımlı (pin'ler, group_vars referansları, host_vars içerirler).
#   Script'i bu haliyle ÇALIŞTIRMA: repo köküne yeniden `inventory/` dizini
#   yaratır ve ürettiği dosyalar (hosts.yml formatı, gömülü parolalar) güncel
#   customers/ konvansiyonuyla uyumlu değildir. customers/ layout'una migrate
#   edilene kadar inventory değişikliklerini doğrudan customers/<env>/*.yml
#   dosyalarında yap; server_ips.json'u IP referansı olarak güncel tut.
# =============================================================================
# server_ips.json'daki sunucu bilgilerini okuyarak Ansible inventory
# dosyalarını (hosts.yml) otomatik olarak oluşturur/günceller.
#
# Kullanım:
#   scripts/inject-inventory.sh              # server_ips.json'daki tüm envler
#   scripts/inject-inventory.sh prod         # sadece prod
#   scripts/inject-inventory.sh dev          # sadece dev
#   scripts/inject-inventory.sh prod --dry-run  # ekrana yazar, dosyaya kaydetmez
#
# Ön koşullar: python3 (standart kütüphane yeterli — jq gerekmez)
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ANSIBLE_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
JSON_FILE="${ANSIBLE_ROOT}/server_ips.json"

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
NC='\033[0m'

info()    { echo -e "${CYAN}[INFO]${NC}  $*"; }
ok()      { echo -e "${GREEN}[OK]${NC}    $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error()   { echo -e "${RED}[ERROR]${NC} $*" >&2; exit 1; }

# --------------------------------------------------------------------------
TARGET_ENV="${1:-all}"
DRY_RUN=false
[[ "${2:-}" == "--dry-run" ]] && DRY_RUN=true

[[ -f "$JSON_FILE" ]] || error "server_ips.json bulunamadı: $JSON_FILE"
python3 -c "import json,sys; json.load(open('$JSON_FILE'))" 2>/dev/null \
  || error "server_ips.json geçersiz JSON: $JSON_FILE"

# --------------------------------------------------------------------------
# GÜVENLİK KAPISI (secret-cleanup 2026-07-07):
# server_ips.json artık plaintext credential (connection.ansible_password /
# ansible_become_password) TAŞIMIYOR — sırlar Ansible Vault / password
# manager'da. Bu script ise inventory'ye gömülü parola üretmeye çalışır.
# Credential kaynağı Vault'a taşınana kadar script'i bilerek durduruyoruz.
# --------------------------------------------------------------------------
if ! python3 -c "import json,sys; d=json.load(open('$JSON_FILE')); sys.exit(0 if any('connection' in e for e in d.get('environments',{}).values()) else 1)"; then
  error "server_ips.json artık credential (connection bloğu) içermiyor — bu LEGACY script inventory'ye plaintext parola gömerdi. Root/become parolaları Ansible Vault (customers/<env>/group_vars/all/vault.yml) veya password manager'da. Script customers/<env>/ layout'una ve Vault-tabanlı credential'a migrate edilmeden ÇALIŞTIRILAMAZ. Inventory'yi elle güncelleyin."
fi

warn "LEGACY: bu script eski inventory/<env>/ layout'una yazar — customers/<env>/ migration'i yapilmadan kullanma (header'a bak)."
info "Kaynak: $JSON_FILE"
info "Hedef : $ANSIBLE_ROOT/inventory/"
$DRY_RUN && warn "DRY-RUN modu — dosyalara yazılmıyor"
echo

# =============================================================================
# Python helper — inventory YAML üreteci
# =============================================================================
# Python heredoc reads os.environ["_DRY_RUN"]; export it so --dry-run is honored.
export _DRY_RUN="$DRY_RUN"
python3 - "$JSON_FILE" "$TARGET_ENV" "$ANSIBLE_ROOT" <<'PYEOF'
import json, sys, os, textwrap
from pathlib import Path

json_file   = sys.argv[1]
target_env  = sys.argv[2]   # "all" | any env name from server_ips.json (e.g. "prod", "dev")
ansible_root = Path(sys.argv[3])

data        = json.loads(Path(json_file).read_text())
envs        = data["environments"]
global_vars = data.get("global_vars", {})

# --------------------------------------------------------------------------
def ip_to_key(hostname: str) -> str:
    """ZRCH-KM01 → zrch-km01  (Ansible host key)"""
    return hostname.lower()

def hostname_slug(hostname: str) -> str:
    """ZRCH-PSQL01 → zrch-psql-01"""
    return hostname.lower()

def write_or_print(path: Path, content: str, dry_run: bool):
    if dry_run:
        print(f"\n{'='*70}")
        print(f"# {path}")
        print('='*70)
        print(content)
    else:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content)
        print(f"\033[0;32m[OK]\033[0m    Oluşturuldu → {path.relative_to(ansible_root)}")

# --------------------------------------------------------------------------
# Şifre uyarısı
# --------------------------------------------------------------------------
def check_password(conn: dict, env_name: str):
    for field in ("ansible_password", "ansible_become_password"):
        val = conn.get(field, "")
        if "BURAYA_SIFRE_GIR" in val or val == "":
            print(f"\033[1;33m[WARN]\033[0m  {env_name}: '{field}' değeri güncellenmemiş → server_ips.json dosyasını düzenleyin")

# --------------------------------------------------------------------------
# PROD — Data Layer (inventory/prod/data.yml)
# --------------------------------------------------------------------------
def gen_prod_data_layer(env_name: str, cfg: dict) -> str:
    conn  = cfg["connection"]
    dl    = cfg.get("data_layer", {})
    infra = cfg.get("infrastructure", {})
    check_password(conn, env_name)

    # Kaç node var → mod belirle
    def mode_for(service):
        nodes = dl.get(service, [])
        return "advanced" if len(nodes) >= 2 else "basic"

    # Dominant deployment mode (en çok kullanılan)
    modes = [mode_for(s) for s in ("postgresql","mongodb","redis","rabbitmq") if dl.get(s)]
    deployment_mode = "advanced" if modes.count("advanced") >= modes.count("basic") else "basic"

    tz         = global_vars.get("timezone", "Europe/Istanbul")
    dns_list   = global_vars.get("dns_servers", [])
    dns_search = global_vars.get("dns_search", "")

    lines = [
        "---",
        "# ============================================================================",
        f"# {env_name.upper()} Environment — Data Layer Inventory",
        "# AUTO-GENERATED by scripts/inject-inventory.sh — server_ips.json'dan üretildi",
        "# Elle düzenleme yapmayın; değişiklikler server_ips.json'a yapılmalıdır.",
        "# ============================================================================",
        "",
        "all:",
        "  vars:",
        f"    env: {env_name}",
        f"    deployment_mode: {deployment_mode}",
        "    tls_enabled: true",
        "    tls_nossl_fallback: true",
        f"    ansible_user: {conn['ansible_user']}",
        f"    ansible_password: \"{conn['ansible_password']}\"",
        f"    ansible_become_password: \"{conn['ansible_become_password']}\"",
        "    ansible_ssh_common_args: \"-o StrictHostKeyChecking=no\"",
        f"    timezone: \"{tz}\"",
    ]
    if dns_list:
        lines.append("    dns_servers:")
        for ip in dns_list:
            lines.append(f"      - {ip}")
    if dns_search:
        lines.append(f"    dns_search: \"{dns_search}\"")
    lines += [
        "",
        "  children:",
    ]

    service_map = {
        "postgresql": {
            "cluster_var": "patroni_cluster_name",
            "cluster_val": f"smp-pg-{env_name}",
            "role_key":    "patroni_role",
        },
        "mongodb": {
            "cluster_var": "mongodb_replicaset_name",
            "cluster_val": f"smp-rs-{env_name}",
            "role_key":    "mongodb_role",
        },
        "rabbitmq": {
            "cluster_var": "rabbitmq_cluster_name",
            "cluster_val": f"smp-rmq-{env_name}",
            "role_key":    "rabbitmq_role",
        },
    }

    # Dedike etcd — data_layer.etcd veya infrastructure.etcd'den al
    etcd_nodes = dl.get("etcd", []) or infra.get("etcd", [])

    # --- etcd Cluster ---
    if etcd_nodes:
        lines += [
            "",
            "    # --- etcd Cluster (Patroni DCS) ---",
            "    etcd:",
            "      hosts:",
        ]
        for node in etcd_nodes:
            lines += [
                f"        {ip_to_key(node['hostname'])}:",
                f"          ansible_host: {node['ip']}",
            ]

    # --- PostgreSQL ---
    pg_nodes = dl.get("postgresql", [])
    if pg_nodes:
        sm = service_map["postgresql"]
        pg_ha = "true" if len(pg_nodes) >= 2 else "false"
        # Dedike etcd varsa external; yoksa PSQL node'larına embedded
        pg_ext_etcd = "true" if etcd_nodes else "false"
        etcd_hosts_str = ",".join(f"{n['ip']}:2379" for n in etcd_nodes) if etcd_nodes else ""

        lines += [
            "",
            "    # --- PostgreSQL Patroni Cluster ---",
            "    postgresql:",
            "      vars:",
            f"        {sm['cluster_var']}: \"{sm['cluster_val']}\"",
            f"        postgresql_ha_enabled: {pg_ha}",
            f"        postgresql_ha_external_etcd: {pg_ext_etcd}",
        ]
        if etcd_hosts_str:
            lines.append(f"        patroni_etcd_hosts: \"{etcd_hosts_str}\"")
        lines.append("      hosts:")
        for node in pg_nodes:
            lines += [
                f"        {ip_to_key(node['hostname'])}:",
                f"          ansible_host: {node['ip']}",
                f"          {sm['role_key']}: {node.get('role','primary')}",
            ]

    # --- MongoDB ---
    mg_nodes = dl.get("mongodb", [])
    if mg_nodes:
        sm = service_map["mongodb"]
        lines += [
            "",
            "    # --- MongoDB ReplicaSet ---",
            "    mongodb:",
            "      vars:",
            f"        {sm['cluster_var']}: \"{sm['cluster_val']}\"",
            "      hosts:",
        ]
        for node in mg_nodes:
            lines += [
                f"        {ip_to_key(node['hostname'])}:",
                f"          ansible_host: {node['ip']}",
                f"          {sm['role_key']}: {node.get('role','primary')}",
            ]

    # --- RabbitMQ ---
    rmq_nodes = dl.get("rabbitmq", [])
    if rmq_nodes:
        sm = service_map["rabbitmq"]
        lines += [
            "",
            "    # --- RabbitMQ Cluster ---",
            "    rabbitmq:",
            "      vars:",
            f"        {sm['cluster_var']}: \"{sm['cluster_val']}\"",
            "      hosts:",
        ]
        for node in rmq_nodes:
            lines += [
                f"        {ip_to_key(node['hostname'])}:",
                f"          ansible_host: {node['ip']}",
                f"          {sm['role_key']}: {node.get('role','disc')}",
            ]

    # --- Redis ---
    rds_nodes = dl.get("redis", [])
    if rds_nodes:
        master_nodes  = [n for n in rds_nodes if n.get("role") == "master"]
        slave_nodes   = [n for n in rds_nodes if n.get("role") != "master"]
        master_ip     = master_nodes[0]["ip"] if master_nodes else rds_nodes[0]["ip"]

        lines += [
            "",
            "    # --- Redis Sentinel ---",
            "    redis:",
            "      children:",
            "        redis_master:",
            "          hosts:",
        ]
        for node in master_nodes or [rds_nodes[0]]:
            lines += [
                f"            {ip_to_key(node['hostname'])}:",
                f"              ansible_host: {node['ip']}",
                "              redis_role: master",
            ]
        if slave_nodes:
            lines += [
                "        redis_slave:",
                "          hosts:",
            ]
            for node in slave_nodes:
                lines += [
                    f"            {ip_to_key(node['hostname'])}:",
                    f"              ansible_host: {node['ip']}",
                    "              redis_role: slave",
                    f"              redis_master_host: {master_ip}",
                ]
        # Sentinel group (tüm redis node'ları)
        lines += [
            "        redis_sentinel:",
            "          hosts:",
        ]
        for node in rds_nodes:
            lines.append(f"            {ip_to_key(node['hostname'])}:")

    # --- Opsiyonel servisler ---
    for svc in ("dragonfly","seaweedfs","ibmmq","kafka","mssql","oracle","clickhouse","spark"):
        nodes = dl.get(svc, [])
        if nodes:
            lines += [
                "",
                f"    # --- {svc.title()} ---",
                f"    {svc}:",
                "      hosts:",
            ]
            for node in nodes:
                lines += [
                    f"        {ip_to_key(node['hostname'])}:",
                    f"          ansible_host: {node['ip']}",
                ]

    # --- Exporters ---
    active = [s for s in ("postgresql","mongodb","rabbitmq","redis","dragonfly","seaweedfs","ibmmq","kafka") if dl.get(s)]
    if active:
        lines += [
            "",
            "    # --- Exporters (all data hosts) ---",
            "    exporters:",
            "      children:",
        ]
        for svc in active:
            lines.append(f"        {svc}:")

    return "\n".join(lines) + "\n"

# --------------------------------------------------------------------------
# PROD — Kubernetes (inventory/prod-k8s/data.yml)
# --------------------------------------------------------------------------
def gen_prod_k8s(env_name: str, cfg: dict) -> str:
    conn = cfg["connection"]
    k8s  = cfg.get("kubernetes", {})
    check_password(conn, env_name)

    masters = k8s.get("masters", [])
    workers = k8s.get("workers", [])
    cpe     = k8s.get("control_plane_endpoint", f"{masters[0]['ip']}:6443" if masters else "TANIMLANMADI:6443")
    cpe_ip  = cpe.split(":")[0]

    node_count = len(masters)
    deployment_mode = "advanced" if node_count >= 2 else "basic"

    lines = [
        "---",
        "# ============================================================================",
        f"# {env_name.upper()} Environment — Kubernetes Cluster Inventory",
        "# AUTO-GENERATED by scripts/inject-inventory.sh — server_ips.json'dan üretildi",
        "# Elle düzenleme yapmayın; değişiklikler server_ips.json'a yapılmalıdır.",
        "# ============================================================================",
        "",
        "all:",
        "  vars:",
        f"    env: {env_name}",
        f"    deployment_mode: {deployment_mode}",
        "    tls_enabled: true",
        "    cert_provider: \"static\"",
        "    firewall_enabled: true",
        f"    ansible_user: {conn['ansible_user']}",
        f"    ansible_password: \"{conn['ansible_password']}\"",
        f"    ansible_become_password: \"{conn['ansible_become_password']}\"",
        "    ansible_ssh_common_args: \"-o StrictHostKeyChecking=no\"",
        "",
        "    # Kubernetes",
        "    kube_nodeport_range: \"30000-32767\"",
        "    kube_metrics_server_enabled: true",
        "    kube_helm_enabled: true",
        "",
        "    kube_apiserver_extra_sans:",
        f"      - \"{cpe_ip}\"",
        "",
        "  children:",
        "    kube_master:",
        "      hosts:",
    ]
    for node in masters:
        lines += [
            f"        {ip_to_key(node['hostname'])}:",
            f"          ansible_host: {node['ip']}",
        ]
    if workers:
        lines += [
            "    kube_worker:",
            "      hosts:",
        ]
        for node in workers:
            lines += [
                f"        {ip_to_key(node['hostname'])}:",
                f"          ansible_host: {node['ip']}",
            ]

    return "\n".join(lines) + "\n"

# --------------------------------------------------------------------------
# group_vars/all.yml — global_vars bloğundan güncelle
# --------------------------------------------------------------------------
def gen_group_vars_all(global_vars: dict, existing_path: Path) -> str:
    """global_vars içindeki alanları group_vars/all.yml'e yazar.
    Mevcut dosyadaki satırlar korunur; sadece ilgili değerler güncellenir."""
    if not global_vars:
        return None

    existing = existing_path.read_text() if existing_path.exists() else ""
    lines = existing.splitlines()
    result = list(lines)

    def update_scalar(key: str, value: str):
        """Tek satır skalar değeri güncelle ya da ekle."""
        for i, line in enumerate(result):
            if line.startswith(f"{key}:"):
                result[i] = f"{key}: \"{value}\""
                return
        result.append(f"{key}: \"{value}\"")

    def update_list(key: str, values: list):
        """Liste değerini güncelle ya da ekle."""
        # Mevcut bloğu bul ve sil
        start = None
        for i, line in enumerate(result):
            if line.startswith(f"{key}:"):
                start = i
                break
        if start is not None:
            end = start + 1
            while end < len(result) and result[end].startswith("  "):
                end += 1
            del result[start:end]
            insert_at = start
        else:
            insert_at = len(result)

        block = [f"{key}:"] + [f"  - {v}" for v in values]
        for j, l in enumerate(block):
            result.insert(insert_at + j, l)

    if "timezone" in global_vars:
        update_scalar("timezone", global_vars["timezone"])

    if "dns_servers" in global_vars:
        update_list("dns_servers", global_vars["dns_servers"])

    if "dns_search" in global_vars:
        update_scalar("dns_search", global_vars["dns_search"])

    return "\n".join(result) + "\n"

# --------------------------------------------------------------------------
# Üretim döngüsü
# --------------------------------------------------------------------------
dry_run = os.environ.get("_DRY_RUN", "false") == "true"

# group_vars/all.yml güncelle
if global_vars:
    all_yml_path = ansible_root / "group_vars" / "all.yml"
    content = gen_group_vars_all(global_vars, all_yml_path)
    if content:
        write_or_print(all_yml_path, content, dry_run)

for env_name, cfg in envs.items():
    if target_env not in ("all", env_name):
        continue

    print(f"\033[0;36m[INFO]\033[0m  [{env_name.upper()}] inventory üretiliyor...")

    # data layer
    dl = cfg.get("data_layer", {})
    has_data = any(dl.get(s) for s in ("postgresql","mongodb","redis","rabbitmq"))
    if has_data:
        content = gen_prod_data_layer(env_name, cfg)
        out_path = ansible_root / "inventory" / env_name / "hosts.yml"
        write_or_print(out_path, content, dry_run)

    # kubernetes → inventory/<env>/k8s.yml (yeni layout)
    k8s = cfg.get("kubernetes", {})
    if k8s.get("masters"):
        content = gen_prod_k8s(env_name, cfg)
        out_path = ansible_root / "inventory" / env_name / "k8s.yml"
        write_or_print(out_path, content, dry_run)

print("\n\033[0;32m[OK]\033[0m    Tüm inventory dosyaları güncellendi.")
PYEOF

STATUS=$?
[[ $STATUS -eq 0 ]] || error "Python generator hata verdi (exit $STATUS)"

echo
if ! $DRY_RUN; then
  info "Kontrol: ansible-playbook --list-hosts ile doğrulayabilirsiniz."
  info "Örnek  : ansible-playbook -i inventory/dev/data.yml playbooks/site.yml --list-hosts"
fi
