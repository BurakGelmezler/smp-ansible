# customers/isbank — on-prem 2.14.6 (ansible)

İş Bankası ansible config, modeled on `customers/vakifkatilim` and
`customers/zurich`, adapted for İşbank's **on-prem OpenShift** + **CyberArk
Conjur** install. Helm/ArgoCD side lives in
`smp-helm/customers/isbank`.

## What differs

| Aspect | zurich | vakifkatilim | **isbank** |
| --- | --- | --- | --- |
| Platform | rke2 | rke2 | **OpenShift** |
| Registry | GHCR | quay.vakifkatilim.local | **icr.isbank/odc** (manual, Twistlock-scanned push) |
| Secrets | Vault (`vault.yml`) | Conjur **Summon** (image) | **Conjur job → k8s Secret** |
| Data layer | ansible-provisioned VMs | ansible-provisioned VMs | **CUSTOMER-MANAGED** (MSSQL/Oracle/Mongo/Redis/Rabbit) |
| Version | dev-latest | 2.14.1 | **2.14.6** |

## ⚠ Data layer is customer-managed
Unlike zurich/vakifkatilim (where ansible provisions the Redis/Rabbit/Mongo/PG VMs),
İşbank's data layer (MSSQL on Oracle hosts, Mongo, Redis, Rabbit) is **operated by
the bank**. So ansible's data-layer provisioning roles are largely **out of scope**
here — `group_vars/all/main.yml` carries the connection/registry/secret metadata,
not VM provisioning. There is **no `vault.yml` / `zz-vault-runtime.yml`** (Conjur, not
Vault).

## ⚠ Secrets = Conjur **job → k8s Secret** (NOT Vault, NOT Summon)
A Conjur job authenticates to the bank's Conjur, reads the PATH refs and writes a
K8s Secret the pods mount. Passwords below resolve from Conjur lookups; fill the
prod `<TODO>` (conjur appliance/account, endpoints) from `clients/isbank` docs.

## Layout
```
group_vars/all/main.yml   customer/env, registries, smp_version, conjur, endpoints
```
Host vars / inventory (if any ansible touches the OpenShift bastion) mirror
`customers/zurich` — add per İşbank bastion access (VPN → terminal server).
