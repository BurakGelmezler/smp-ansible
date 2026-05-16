# customer-docs

Renders per-customer operator documentation from Jinja2 templates into
`customers/<env>/docs/`. Run after install so docs reflect actual deployed state.

## What it produces

Per env, 4 artifacts driven by `customer_docs_render` list in `group_vars/all/main.yml`:

| File | Template | Purpose |
|------|----------|---------|
| `<CODE>-VM-INVENTORY.md`    | `vm-inventory.md.j2`    | VM tablosu — Hostname / IP / vCPU / RAM / Disk / OS / Kernel. Hardware kolonları ansible facts'tan (gather_subset=[min,hardware,mounts]) |
| `<CODE>-ACCESS.md`          | `access.md.j2`          | Vault-pass file path + cluster info + servis erişim + §99 customer-specific notes hook |
| `<CODE>-DELIVERY-REPORT.md` | `delivery-report.md.j2` | Install sonrası delivery raporu |
| `open-bookmarks.ps1`        | `open-bookmarks.ps1.j2` | Windows PowerShell — servis URL'lerini Chrome'da açar |

`<CODE>` her env'in `customer_code` değerinden gelir (DEV / UAT / PROD / ZRH / PROD-MTA — 5 env aynı parity).

## Mimari — 2 phase

`playbooks/docs.yml`:

| Phase | Hosts | İş |
|-------|-------|------|
| 1 | `all` | Ansible facts topla (`gather_facts: true`, `gather_subset=[min, hardware, mounts]`). `ignore_unreachable: true` — decommissioned/firewalled host'lar bloklamaz |
| 2 | `localhost` | `customer-docs` role'unu çalıştır → templates → `customers/<env>/docs/`. Phase 1'in `hostvars[*]` cache'i kullanılır |

## Standart komut

```bash
ansible-playbook \
  -i customers/<env>/k8s.yml \
  -i customers/<env>/data.yml \
  -i customers/<env>/apigateway.yml \
  playbooks/docs.yml \
  -e @customers/<env>/group_vars/all/vault.yml \
  --vault-password-file ~/.config/ansible/<env>-vault-pass
```

3 inventory file ayrı ayrı geçilmeli — tek `-i` ile sadece o grup'taki host'lar tablolarda gözükür. PROD-MTA istisna (K8s-only, sadece `k8s.yml`).

## Per-env örnek

```bash
# DEV
ansible-playbook -i customers/dev/k8s.yml -i customers/dev/data.yml -i customers/dev/apigateway.yml \
  playbooks/docs.yml -e @customers/dev/group_vars/all/vault.yml \
  --vault-password-file ~/.config/ansible/dev-vault-pass

# UAT
ansible-playbook -i customers/uat/k8s.yml -i customers/uat/data.yml -i customers/uat/apigateway.yml \
  playbooks/docs.yml -e @customers/uat/group_vars/all/vault.yml \
  --vault-password-file ~/.config/ansible/uat-vault-pass

# ZRH
ansible-playbook -i customers/zurich/k8s.yml -i customers/zurich/data.yml -i customers/zurich/apigateway.yml \
  playbooks/docs.yml -e @customers/zurich/group_vars/all/vault.yml \
  --vault-password-file ~/.config/ansible/zurich-vault-pass

# PROD (Bulutistan)
ansible-playbook -i customers/prod/k8s.yml -i customers/prod/data.yml -i customers/prod/apigateway.yml \
  playbooks/docs.yml -e @customers/prod/group_vars/all/vault.yml \
  --vault-password-file ~/.config/ansible/prod-vault-pass

# PROD-MTA (K8s-only)
ansible-playbook -i customers/prod-mta/k8s.yml \
  playbooks/docs.yml -e @customers/prod-mta/group_vars/all/vault.yml \
  --vault-password-file ~/.config/ansible/prod-mta-vault-pass
```

## §99 Customer-Specific Notes hook (PR #131)

`access.md.j2`'nin sonunda standart §99 bölümü var — env-spesifik açıklamalar/uyarılar/açık konular `group_vars/all/main.yml::customer_extra_sections` multi-line string'inden gelir. Tüm env'lerde aynı template shape, env'e özel parçalar §99'a inject.

Örnek (`customers/prod/group_vars/all/main.yml`):

```yaml
customer_extra_sections: |
  ## CDP Spark
  ...
  ## Data Layer DIŞ DOKUNULMAYACAK
  ...
  ## Tier 1-4 Install Order
  ...
```

Hand-maintained docs'taki kritik içerik §99 hook ile preserve edildi (PR #133 — 5 env enrichment).

## Doc'u manuel düzenleme YAPMA

Render output'lar Git'te commit edilir ama **kaynak hakikat** template + group_vars'tır. Manuel edit yapma — sonraki `docs.yml` koşturmasında üzerine yazılır. Değişiklik gerekiyorsa:

- Template'i düzelt: `roles/customer-docs/templates/*.j2`
- Env-spesifik: `customers/<env>/group_vars/all/main.yml::customer_extra_sections`
- Yeni doc tipi: `customer_docs_render` listesine ekle + template yarat

Re-render et, output Git diff'le PR'la.

## SRE pod'dan render (operator Mac olmadığında)

Her cluster'da `smp-sre` namespace'de ansible yüklü pod var:

```bash
ENV=uat
POD=$(kubectl --kubeconfig ~/.kube/${ENV}-config -n smp-sre get pods --no-headers | awk '{print $1}' | head -1)

# SSH key + vault-pass kopyala
cat ~/.ssh/${ENV}-thor | kubectl --kubeconfig ~/.kube/${ENV}-config -n smp-sre exec -i -c sre $POD -- \
  bash -c "cat > /root/.ssh/${ENV}-thor && chmod 600 /root/.ssh/${ENV}-thor"

cat ~/.config/ansible/${ENV}-vault-pass | kubectl --kubeconfig ~/.kube/${ENV}-config -n smp-sre exec -i -c sre $POD -- \
  bash -c "mkdir -p /root/.config/ansible && cat > /root/.config/ansible/${ENV}-vault-pass && chmod 600 /root/.config/ansible/${ENV}-vault-pass"

# Repo clone + render
GH_PAT=$(gh auth token)
kubectl --kubeconfig ~/.kube/${ENV}-config -n smp-sre exec -c sre $POD -- bash -c "
  cd /tmp && rm -rf smp-ansible
  git clone --depth 1 --branch main https://x-access-token:$GH_PAT@github.com/smartmessage/smp-ansible.git
  cd smp-ansible
  ansible-playbook -i customers/${ENV}/k8s.yml -i customers/${ENV}/data.yml -i customers/${ENV}/apigateway.yml \
    playbooks/docs.yml -e @customers/${ENV}/group_vars/all/vault.yml \
    --vault-password-file /root/.config/ansible/${ENV}-vault-pass
"

# Branch + push (PR'ı GitHub UI'dan veya gh CLI'dan aç)
kubectl --kubeconfig ~/.kube/${ENV}-config -n smp-sre exec -c sre $POD -- bash -c "
  cd /tmp/smp-ansible
  git config user.email 'noreply@anthropic.com'
  git config user.name 'SRE pod render'
  git checkout -b chore/${ENV}-docs-render-\$(date +%Y-%m-%d)
  git add customers/${ENV}/docs/
  git commit -m 'docs(${ENV}): render via SRE pod'
  git remote set-url origin https://x-access-token:$GH_PAT@github.com/smartmessage/smp-ansible.git
  git push -u origin chore/${ENV}-docs-render-\$(date +%Y-%m-%d)
"
```

PROD-MTA için thor SSH key Vault'tan çekilir (`smp/infrastructure/ssh_keys/prod_thor`), operator Mac'ine kopyalama gerekmez.

## `_archive/` — hand-maintained snapshot'lar

`customers/<env>/docs/_archive/<DOC>-handmaintained-2026-05-13.md` dosyaları, PR #131 5-env auto-render geçişi sırasında **bir kez manuel olarak** preserve edildi. Role'da otomatik backup mekanizması yok — render her zaman `_archive/` dışındaki dosyalara yazar, archive dokunulmaz.

Eski içeriğe ihtiyaç olursa archive'a bak. Yeni doc render'ları üst klasörde (`customers/<env>/docs/<CODE>-*.md`) yer alır.

## Sık karşılaşılan sorunlar

| Belirti | Sebep | Çözüm |
|---------|-------|-------|
| Permission denied (publickey) SRE pod'da SSH | Git-bash UNC path translation | `kubectl exec ... -- bash -c '...'` ile komutu sar |
| Tablo'da `?` (vCPU/RAM/Disk) | Host gather_facts'a yanıt vermedi (unreachable) | SSH erişimi düzelt, playbook'u tekrar koştur |
| Filename `<env>` adıyla değil (örn. PRD vs PROD) | `customer_code` group_var | `customers/<env>/group_vars/all/main.yml::customer_code` düzelt |
| Yeni VM tablo'da yok | Inventory'de değil | 3 inventory dosyasından birine ekle (k8s.yml / data.yml / apigateway.yml) |

## Versioning

- **2026-05-13** (PR #128-131, #133): 5-env auto-render aktive — hand-maintained docs → `_archive/`, §99 hook eklendi, customer_extra_sections per-env enrichment
- **2026-05-16** (PR #149): `vm-inventory.md.j2` enrichment — vCPU/RAM/Disk/OS/Kernel kolonları + `docs.yml` Phase 1 gather_facts
- **2026-05-16** (PR #156): `customer_code: PRD` → `PROD` (PROD docs filename parity)
