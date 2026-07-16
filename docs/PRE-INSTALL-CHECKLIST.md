# Pre-Install Checklist (GHCR-only / air-gapped SMP install)

What must be true **before** running the install playbooks. Compiled from the 2026-06
AWS `awstest` end-to-end validation, which surfaced every gap below the hard way.

Read together with [`CONTROL-NODE-BOOTSTRAP.md`](CONTROL-NODE-BOOTSTRAP.md) (where
ansible runs from) and platform-artifacts `INSTALL-ORDER.md` (the tier sequence).

---

## 0. GHCR / mirror (the artifact source)

- [ ] The `platform-artifacts` mirror-bundle pipeline is **green for the target
      `product_version`** and GHCR is fully populated (vendor RPMs, RKE2 airgap,
      images, charts, oras, etc.). A missing/mis-tagged artifact = install blocker.
- [ ] A **GHCR PAT** with `read:packages` on the `smartmessage` org (or the customer
      Harbor robot creds). This is `artifact_registry_password` below.

## 1. Control node

See [`CONTROL-NODE-BOOTSTRAP.md`](CONTROL-NODE-BOOTSTRAP.md). In short:

- [ ] NOT the Windows operator laptop (ansible/`cryptography`/`jq`/`python3` don't
      install cleanly there).
- [ ] A Linux host **inside the install network** — prefer the **kube master** (a
      DMZ-placed apigateway host often can't reach the data/k8s subnets).
- [ ] `ansible-core`, `git`, `jq`, `sshpass` installed + `ansible-galaxy collection
      install -r requirements.yml`.
- [ ] The install SSH key present on the control node and authorized (for the
      connection user) on **every** node; the control node reaches each node's
      **private** IP on :22.

## 2. Per-VM / OS prerequisites

The roles target a customer **golden image**. A minimal cloud image (e.g. stock
Rocky 9 AMI) is missing several things the golden image has:

- [ ] **Operator/SSH user** exists on every node. SM-internal = `thor` (created by
      Tier 0 `vm-bootstrap.yml`). A **customer-supplied VM follows THEIR policy** —
      whatever user they give is the `ansible_user`; `rke2_kubeconfig_user` defaults
      to it (no `thor` assumption). If you skip `vm-bootstrap.yml`, make sure the
      `ansible_user` already exists.
- [ ] **`firewalld`** available (now in `common_packages`; needs an OS repo to install
      — see `os_mirror_base`). RKE2 masks it on k8s nodes (intentional).
- [ ] **DNS that resolves** from the nodes. The `common` default `dns_servers` is the
      SM-internal resolver (`10.111.74.10`) — **override `dns_servers`** for any other
      environment or `dnf`/GHCR lookups fail.
- [ ] **OS package source.** Base packages (BaseOS/AppStream/CRB) are **NOT in GHCR**.
      Either the nodes' own repos work (connected) or set `os_mirror_base` to the
      customer Rocky/RHEL mirror (air-gap). `common` now **warns** (not fails) if unset.
- [ ] Time sync reachable (chrony NTP source) — clock skew >5 min breaks Vault/KMS.
- [ ] **APGW/nginx (DMZ) → k8s worker TCP :31311 (Loki NodePort)** firewall izni.
      Nginx VM'lerinde Loki agent (access/error log shipping → cluster Loki) çalışır;
      kural açık değilse agent sessizce biriktirir/kaybeder. Kural **worker node'lara**
      açılmalı (control-plane VIP NodePort SERVE ETMEZ — Vault 30820 ile aynı tuzak).
      Örn. PROD FortiGate: `10.135.9.0/24 → prod worker :31311/TCP (allow)`.
      Preflight'taki `Loki NodePort reachability` kontrolü bunu doğrular
      (`loki_worker_ips` inventory'de tanımlıysa).

## 3. Inventory — required vars & gotchas

Per env: `customers/<env>/{data,k8s,apigateway}.yml` + `group_vars/all/main.yml`.
The non-obvious ones (each cost a failed run in awstest):

| Var | Why / gotcha |
|---|---|
| `use_internal_mirror: true` | GHCR-only path. Pinned `true` in `playbooks/group_vars/all/registries.yml`. |
| `artifact_base_url`, `image_registry`, `product_image_registry`, `component_image_registry` | `ghcr.io/smartmessage` (or customer Harbor). |
| `artifact_registry_username` / `artifact_registry_password` | GHCR PAT (or `gitlab_deploy_token` legacy name some roles read). |
| **`smp_version`** | MUST be set, else `common` loads an older `releases/v<old>.yml` and `ghcr-pull` requests the WRONG tags. |
| **`os_mirror_base`** | Pinned `""` in `playbooks/group_vars/all/registries.yml`, which **overrides inventory group_vars** → set it as an **extra-var** (`-e os_mirror_base=…`) or it stays empty. |
| **`rke2_token`** | **REQUIRED** pre-shared cluster join secret. If unset, the master generates a random token and **workers cannot join** (`--token is required`). Set a chosen secret BEFORE first run. |
| `rke2_vip_address` | = master **private** IP (worker join; public hairpin TLS stalls in-VPC). With kube-vip off this is the API endpoint. |
| `dns_servers` | Override the SM-internal default. |
| `common_firewall_enabled: false` (k8s.yml) | k8s nodes: RKE2 masks firewalld → `common` must not manage it (else a re-run hits the masked unit). |
| `edge_security_enabled: true` (apigateway) | Default OFF → fail2ban/threat-intel **silently skipped** otherwise. |
| `cert_provider` / `tls_enabled` | `static` (PEMs in `certs/`), `vault` (Vault PKI), or `tls_enabled: false` (lab). **Conjur is NOT a CA** — Conjur-model customers use their own PKI. |
| **`nginx_tls_use_vault_agent`** (apigateway) | Decides the **APGW frontend cert** when `cert_provider: vault`. The apigateway play deliberately skips both the static and the Vault-PKI cert phases for DMZ APGW hosts, so the cert comes from exactly one of: `true` → `vault-agent` pulls it from Vault KV `smp/data/certificates/apgw_tls` (seeded by the nginx role's `bootstrap-vault-cert.yml`, which **only runs when this flag is `true`**); `false` → the nginx role writes the cert itself (customer cert via `nginx_tls_cert_src`, else self-signed). Setting `false` **without** a cert source used to leave nginx with no `server.crt` and fail to start — the role now self-signs as a fallback (smp-ansible#247), but **pick the intended path explicitly**. |
| **`customer`** | **REQUIRED** for every env. `site.yml` finishes with `docs.yml` → `customer-docs`, which renders into `customers/{{ customer }}/docs/`. Unset → `customer_docs_dir` undefined → localhost `failed=1` at the very end of an otherwise-green run. `dev`/`zurich`/`uat`/`prod` all set it; new envs (and the `customer_code`/`customer_display_name` derived from it) must too. |
| `rke2_kubeconfig_user` | Optional override; defaults to `ansible_user`. Set only if the kubeconfig must go to a user other than the SSH user. |

## 4. Secrets backend — Vault vs Conjur (decide first)

- **Vault model (default):** `smp-sre` carries HashiCorp Vault (KV + PKI). Certs via
  Vault PKI (`cert_provider: vault`) + `vault-agent` auto-renew; pod secrets via VSO.
- **Conjur model (e.g. vakifkatilim):** customer's **own Conjur + Summon**, **NO
  Vault**. Pod secrets injected by **Summon at the container entrypoint** (needs
  product images built with the Summon entrypoint + `secrets.yml`). Certs = the
  **customer's own PKI** (Conjur is not a CA; it can only store cert material). Set
  the product charts' secret provider accordingly; do not deploy Vault.

## 5. Install order (tiers)

0. `vm-bootstrap.yml` — Tier 0 OS harden + create ops user. ⚠ It also locks `sshd`
   (PermitRootLogin no) — switch `ansible_user` to the ops user afterwards.
1. `kubernetes.yml` — RKE2 cluster, **from the control node**. K8s must be up first.
2. `smp-sre` (Vault) **OR** Conjur — deployed INTO the cluster.
3. Data layer (`site.yml` / category playbooks) — from the smp-sre pod.
4. `apigateway.yml` + ArgoCD app-of-apps.

> Quick smoke (skips Tier 0 hardening) on a connected lab:
> `ansible-playbook -i customers/<env>/k8s.yml playbooks/kubernetes.yml -e os_mirror_base=<rocky-mirror> -e smp_version=<ver>`
> with `rke2_token`, `dns_servers`, `common_firewall_enabled:false` already in the inventory.
