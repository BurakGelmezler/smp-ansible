# Vault AWS KMS Auto-Unseal — How It Works

How a Vault pod goes from "just started" to "ready to serve secrets" with
**zero manual key entry**. Companion to the migration runbook
(`VAULT-KMS-SEAL-MIGRATION.md`) — that one is the *how to migrate*, this one
is the *how it works afterwards*.

---

## TL;DR

Before: every Vault pod restart needed an operator to manually type 3 of 5
Shamir unseal keys. After: the pod asks AWS KMS to decrypt its master key
and unseals itself. Operators only touch keys in a real disaster.

---

## The problem we had

Vault's storage is always encrypted at rest with a **master key**. The
master key itself has to be protected — Vault never writes it to disk in
the clear. *Unsealing* = reconstructing the master key in memory.

With **Shamir** seal (the default), the master key is split into 5 shares;
any 3 reconstruct it. Those 3 shares must be typed in by a human after
**every** pod start:

```
  pod starts ──> sealed ──> operator types key 1 ──> 1/3
                              operator types key 2 ──> 2/3
                              operator types key 3 ──> 3/3 ──> unsealed
```

Every pod restart, every node reboot, every disk-pressure eviction, every
mass-seal event (e.g. 2026-05-12) = a human in the loop, 5–15 min downtime,
3 pods × 3 keys.

---

## The solution: AWS KMS auto-unseal

Instead of splitting the master key among humans, Vault **wraps** (encrypts)
the master key with an AWS KMS key. The wrapped blob is safe to store
alongside Vault's data. On boot, Vault calls KMS to **unwrap** it.

```
            ┌──────────────────────────── AWS (eu-central-1) ─────────────┐
            │                                                             │
            │   KMS key  vault-autounseal-<env>   (never leaves AWS)       │
            │        ▲                    │                               │
            │  Encrypt│                   │Decrypt                        │
            └────────┼───────────────────┼───────────────────────────────┘
                     │                   │
        (migration,  │                   │  (every pod boot)
         one time)   │                   ▼
            ┌────────┴───────────────────────────────┐
            │  Vault pod (smp-secret namespace)       │
            │                                        │
            │  raft storage:                         │
            │    └─ encrypted master-key blob  ──────┼──┐
            │                                        │  │ unwrap request
            │  env (from K8s Secret vault-kms-creds): │  │
            │    AWS_ACCESS_KEY_ID                    │  │
            │    AWS_SECRET_ACCESS_KEY                │  │
            └────────────────────────────────────────┘  │
                                                         ▼
                                          master key in memory → UNSEALED
```

The KMS key **never leaves AWS**. Vault only ever sends "please decrypt this
blob" and gets back the plaintext master key over TLS. AWS does the crypto.

---

## Boot / unseal sequence (what happens on every pod start)

```
 1. K8s schedules the Vault pod
        │
 2. Pod reads its config (ConfigMap vault-config) — contains:
        seal "awskms" {
          region     = "eu-central-1"
          kms_key_id  = "<this env's key>"
        }
        │
 3. Pod reads AWS creds from env vars
        AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY
        (injected from K8s Secret vault-kms-creds)
        │
 4. Vault process starts → reads the encrypted master-key blob from raft
        │
 5. Vault calls AWS KMS:  kms:Decrypt(blob)   ──── HTTPS ───▶ AWS
        │                                                      │
        │  ◀──────────────── plaintext master key ─────────────┘
        │
 6. Master key now in memory → Vault is UNSEALED
        │
 7. Pod's readiness probe goes green → K8s marks pod Ready
        │
 8. Pod rejoins the raft cluster, serves API traffic

   Total: a few seconds. No human. No keys typed.
```

If the pod is a standby it then follows the raft leader; if it wins
leader election it becomes active. Either way it was already unsealed in
step 6 — KMS auto-unseal happens *before* HA role is decided.

---

## Before vs after

| | Shamir (before) | AWS KMS auto-unseal (after) |
|---|---|---|
| Pod restart | operator types 3 keys per pod | automatic, ~seconds |
| Node reboot | manual unseal all 3 pods | automatic |
| Mass seal event | 15 min, 9 key entries | self-heals |
| Master key protection | 5 shares, 3-of-5 with humans | wrapped by AWS KMS key |
| `Seal Type` in `vault status` | `shamir` | `awskms` |
| `Recovery Seal Type` | — | `shamir` (the 5 old keys live on as recovery keys) |
| Humans needed for | every unseal | break-glass only |

---

## What changed where (the moving parts)

```
 smp-helm  (chart — the Vault deployment)
   customers/<env>/values/vault.yaml
     ├─ server.ha.raft.config         → adds the  seal "awskms"  stanza
     └─ server.extraSecretEnvironmentVars → injects AWS creds as env vars

 smp-ansible  (creds bootstrap — runs before the chart)
   roles/vault-kms-creds + playbooks/vault-kms-creds.yml
     └─ creates K8s Secret  vault-kms-creds  in smp-secret
        (access_key_id / secret_access_key)
   customers/<env>/group_vars/all/vault.yml
     └─ vault_kms_access_key_id / vault_kms_secret_access_key (ansible-vault encrypted)

 AWS  (account 280868917030, region eu-central-1)
   IAM user  vault-autounseal-svc
     └─ may only: kms:Encrypt / Decrypt / DescribeKey / GenerateDataKey
        on the 5 per-env keys — nothing else
   5 KMS keys, one per env (blast-radius isolation)
```

**Why the K8s Secret is created by ansible, not Vault Secrets Operator (VSO):**
VSO pulls secrets *from Vault*. But Vault needs `vault-kms-creds` to *unseal*.
If the creds lived in Vault, unsealing Vault would depend on Vault already
being unsealed — a deadlock. So the creds are bootstrapped out-of-band by
ansible.

---

## Per-environment KMS keys

Each env has its own KMS key so a compromise / accidental disable of one key
only affects one cluster.

| Env       | KMS key id                             |
|-----------|----------------------------------------|
| DEV       | `13ca6f47-94f1-4867-afc4-16e7534fe517` |
| UAT       | `b5eec4ab-311e-42f4-a828-ee4cc6e6691d` |
| PROD      | `7b429365-f197-4b2e-b656-24e63d3c62c9` |
| PROD-MTA  | `e1ca0ae5-cebf-4780-a0c6-32a138adf20a` |
| ZRH       | `525f67fa-5232-4b44-83fc-b29864233f3d` |

All in AWS account `280868917030`, region `eu-central-1`, accessed by the
single IAM user `vault-autounseal-svc`.

---

## Failure modes & break-glass

### "What if AWS / KMS is unreachable when a pod boots?"

The pod stays **sealed** and `not Ready` — it retries the KMS call. As long
as the *other* raft nodes are up and unsealed, the cluster keeps serving;
the one pod just can't join until KMS is reachable again. If **all** pods
restart while KMS is unreachable, the cluster is down until connectivity
returns — same blast radius as "all 3 pods down" under Shamir, except the
fix is "restore network" instead of "find 3 humans with keys".

### "What if the KMS key is deleted / disabled?"

This is the real disaster. The master key can no longer be unwrapped. This
is what the **recovery keys** are for:

- The 5 old Shamir keys did **not** disappear at migration — they were
  converted to **recovery keys** (`Recovery Seal Type: shamir`, same values).
- With 3 of 5 recovery keys you can run `vault operator unseal` /
  `generate-root` / re-key — i.e. recover the cluster even with KMS gone.
- The recovery keys are in each env's `vault.yml` (ansible-vault encrypted).

So the safety net is unchanged from before — it just moved from "needed
every boot" to "needed only in a disaster".

### "What if the raft data itself is corrupted?"

KMS has nothing to do with this. The real data backup is the **raft
snapshot** taken before every migration (and by the daily snapshot CronJob).
Restore with `vault operator raft snapshot restore`. KMS only protects the
*master key*, not the *data*.

---

## Operational notes

- `vault status` should show `Seal Type: awskms` + `Recovery Seal Type: shamir`
  on a migrated cluster. If it shows `shamir` for Seal Type, the env hasn't
  been migrated yet.
- The daily raft-snapshot CronJob is unaffected — it keeps running.
- KMS cost is negligible (~$1/key/month + a handful of API calls per pod
  boot).
- Rotating the IAM access key: update `vault_kms_*` in all 5 `vault.yml`,
  re-run `vault-kms-creds.yml` per env, restart Vault pods (they auto-unseal
  with the new creds), then deactivate the old key in AWS IAM.
