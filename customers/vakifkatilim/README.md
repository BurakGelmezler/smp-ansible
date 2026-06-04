# customers/vakifkatilim — ansible (on-prem 2.14.1, Conjur)

vakifkatilim customer install vars, modeled on `customers/zurich` but adapted
for **on-prem / air-gapped 2.14.1** with **Conjur** secrets.

## Key differences vs zurich
| Aspect | zurich | vakifkatilim |
| --- | --- | --- |
| `smp_version` | 2.14.3 | **2.14.1** |
| Registry | GHCR | **quay.vakifkatilim.local** (`use_internal_mirror: true`) |
| Secrets | HashiCorp Vault (`vault.yml`, `zz-vault-runtime.yml`, `vault_kv2_get`) | **Conjur (Summon)** — `secret_provider: conjur`, **no vault files** |

## Layout (this foundation)
```
group_vars/all/main.yml   env/customer/version/registry/conjur + admin pw via Conjur
README.md
```

## To complete (mirror zurich, fill from customer infra)
1. `host_vars/<vkf-host>.yml` — per-VM (apgw/etcd/kubm/data/...) like
   `customers/zurich/host_vars/zrh-*.yml`.
2. `apigateway.yml`, `data.yml` — like zurich's.
3. `docs/VKF-ACCESS.md`, `VKF-VM-INVENTORY.md` — customer access + inventory.
4. Conjur appliance URL / account / authn + policy (see
   `clients/vakifkatilim/SmartMessageConjurSummonEntegrasyonu.md`).
5. Confirm component versions pin to `platform-artifacts/releases/v2.14.1.yml`
   and the 2.14.1 bundle is mirrored into `quay.vakifkatilim.local`.

## Secret model (Conjur, NOT Vault) — two injection points
No `vault.yml` / `zz-vault-runtime.yml` here. Conjur is used in **two** places:
1. **App pods (runtime): Conjur Summon**, baked into the container entrypoint
   (`summon -f secrets.yml <app>` → virtual env vars). The framework's
   `SecretProvider` is **BYPASSED** (not set to Conjur or Vault — Summon injects
   externally). This ships in the image, NOT via ansible.
2. **Ansible (data-layer provisioning)**: the PG/Redis/Mongo/Rabbit admin
   passwords (`conjur_*` vars in `main.yml`) resolve from Conjur via the ansible
   Conjur lookup (`cyberark.conjur.conjur_variable`) — the Conjur analogue of
   zurich's Vault `zz-vault-runtime.yml`.

No vault-secrets-operator / Vault Agent / Vault PKI. TLS certs come from the
customer's own PKI (delivered as K8s TLS secrets + CA bundle), and cert material
is also reachable to pods via Summon.
