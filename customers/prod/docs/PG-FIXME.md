# PROD PostgreSQL — cutover sonrası düzeltmeler (DURUM)

> PG14→18 blue/green cutover TAMAMLANDI (2026-06-29). App'ler yeni cluster'da (`.211/.212/.213`, PG18). Eski PG14 (`LSAPP-BLTPGR-01/02/03` = `.177/.178/.179`) durduruldu (postgres stop + Patroni disabled) + Bulutistan iadesi bildirildi.
> Aşağıdaki Vault/ansible tutarsızlıkları **bu session'da düzeltildi** (canlı doğrulandı). Kalan 2 madde karar/kapsam gerektiriyor.

## ✅ DÜZELTİLDİ + DOĞRULANDI

### 1. Vault `vm_root` — yeni cluster entry'leri yeni IP'lere güncellendi
Eski hali: `prd-y-psql-01/02/03` → `.177-179` (LSAPP-BLTPGR), `prd-y-etcd-01/02/03` → `.155-157` (LSAPP-BLTETC) — hepsi STALE.
**Yapılan:** eski içerik `vm_root/lsapp-bltpgr-01/02/03` + `lsapp-bltetc-01/02/03`'e arşivlendi; `prd-y-psql-*` → `.211/.212/.213`, `prd-y-etcd-*` → `.214/.215/.216` olarak güncellendi.
**Erişim notu (önemli):** Yeni node'larda **root SSH password-login KAPALI** — erişim `thor / <REDACTED — rotate> + sudo`. vm_root entry'lerine `ssh_user=thor`, `ssh_password=...`, `root_password=''` + açıklama notu yazıldı (eski `root_password` şeması yeni node'lara uymuyor — vm_root tüketicileri root yerine thor+sudo kullanmalı).

### 2. Vault `sql_admin` parolası — yeni cluster postgres'e güncellendi  *(kritik fix)*
Eski hali: `sql_admin.password` = ESKİ cluster postgres parolası → yeni cluster'da postgres-superuser login FAIL.
**Yapılan:** `sql_admin.password` → yeni cluster postgres parolası. **Doğrulandı:** `psql -h 10.135.9.230 -p 5002 -U postgres` → OK, `.213` v18.4. *(server/port/user/db korundu.)*

### 3. CLAUDE.md canonical key adı düzeltildi
`sql_{...,postgres}` → `sql_{...,admin}`. (Ansible gerçekte `lookup('...data_layer/sql_admin...')` kullanıyor — LOUD FAIL riski yoktu, sadece doc yanlıştı.)

### + Generated doc'lar + inventory (bu session)
- `customers/prod/data.yml`: `postgresql` group → yeni IP'ler (`.211-213`) + yeni `etcd` group (`.214-216`)
- `group_vars/all/main.yml` + `PROD-ACCESS.md` + `PROD-VM-INVENTORY.md`: PG IP/specs yeni + §2.7 etcd eklendi (MD'ler generated → `playbooks/docs.yml` regen ile resmî yenilenir, vault-pass gerekir)
- `data-pg18.yml` header: "geçiş TAMAMLANDI" notu

## ✅ DOĞRU olanlar *(dokunma)*
- App creds `sql_default/sql_replica/sql_common_*` → VIP `10.135.9.230` :5002/:5003 → yeni cluster, smp_app login OK.
- HAProxy 3+1 katman (k8s + VM .71/.72 + DMZ .230) hepsi `.211-213`'e gidiyor.

## ⏳ KALAN *(karar/kapsam)*
1. **Inventory reconcile:** `data.yml` (monitoring/exporter) ve `data-pg18.yml` (provisioning) ikisi de yeni cluster'ı tanımlıyor → hangisi canonical? `server_ips.json` PG içermiyor. (Diğer session'ın bahsettiği `customers/prod-dl/` bu repo state'inde YOK — sadece `customers/prod/`.)
2. **"DIŞ data-layer" tabloları** (`PROD-ACCESS.md` + `group_vars`): PG satırı düzeltildi ama **RabbitMQ (.202-204) / Redis (.174-176) / Mongo (.122-124)** satırları kendi migration'larından eski olabilir — ayrı temizlik (PG kapsamı dışıydı).
