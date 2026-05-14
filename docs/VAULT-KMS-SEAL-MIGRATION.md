# Vault Shamir → AWS KMS Seal Migration Runbook

Migrates a Vault HA Raft cluster from manual Shamir unseal (5/3) to AWS KMS
auto-unseal. After migration, Vault pods auto-unseal on restart — no more
manual `vault operator unseal` after pod restarts / disk pressure / mass seal
events.

The old Shamir keys become **recovery keys** (same values, kept for break-glass
— e.g. KMS key deleted/disabled).

## Scope

5 environments, each with its own KMS key (AWS account `280868917030`,
region `eu-central-1`, IAM user `vault-autounseal-svc`):

| Env       | KMS key id                             |
|-----------|----------------------------------------|
| DEV       | `13ca6f47-94f1-4867-afc4-16e7534fe517` |
| UAT       | `b5eec4ab-311e-42f4-a828-ee4cc6e6691d` |
| PROD      | `7b429365-f197-4b2e-b656-24e63d3c62c9` |
| PROD-MTA  | `e1ca0ae5-cebf-4780-a0c6-32a138adf20a` |
| ZRH       | `525f67fa-5232-4b44-83fc-b29864233f3d` |

Rollout order: **UAT → DEV → ZRH → PROD-MTA → PROD** (UAT first as the
rehearsal env).

## Prerequisites

- `vault_kms_access_key_id` + `vault_kms_secret_access_key` set in
  `customers/<env>/group_vars/all/vault.yml` (ansible-vault encrypted).
- smp-helm vault chart values for the env contain the `seal "awskms"` stanza
  in `server.ha.raft.config` + `server.extraSecretEnvironmentVars` referencing
  the `vault-kms-creds` Secret (branch `feat/vault-aws-kms-autounseal`).
- The 3 Shamir unseal keys for the env (from `vault.yml` → `vault_unseal_keys`).
- **Node clocks synced (chronyd active on every node).** AWS Signature V4
  rejects any request whose timestamp is >5 min off AWS time with
  `InvalidSignatureException: Signature expired`. If chronyd is inactive and
  the node clock has drifted, the Vault pod CrashLoopBackOffs at startup
  ("error parsing Seal configuration") and never unseals. Verify before
  migrating:
  ```bash
  # on every node:
  sudo systemctl is-active chronyd        # must be "active"
  sudo chronyc tracking | grep 'System time'   # must be < a few seconds
  ```
  Fix: `sudo systemctl enable --now chronyd && sudo chronyc makestep` (wait
  ~20s after start for chrony to reach an NTP source before makestep takes
  effect). PROD-MTA 2026-05-14: chronyd was inactive on all 8 nodes, 26-min
  skew, KMS migration CrashLooped until clocks were stepped.
- **Pod egress to KMS works.** From a pod in `smp-secret`:
  `nslookup kms.eu-central-1.amazonaws.com` must resolve and the endpoint
  must be reachable. PROD-MTA 2026-05-14: a separate cilium misconfig
  (`k8sServiceHost` pointing at a dead IP) had broken pod DNS cluster-wide —
  unrelated to Vault but it surfaced during this migration. Pre-check pod
  networking, don't assume.

## Per-env migration steps

All `kubectl` runs from `kube_master[0]` over SSH (`thor` user, sudo) with
`KUBECONFIG=/etc/rancher/rke2/rke2.yaml`.

### 1. Backup (mandatory)

```bash
# Raft snapshot via the leader (follow redirects — NodePort round-robins).
curl -sL -H "X-Vault-Token: <root-token>" \
  http://<env-vault-url>:30820/v1/sys/storage/raft/snapshot \
  -o <env>-vault-raft-$(date +%Y%m%d-%H%M%S).snap
gunzip -t <env>-vault-raft-*.snap   # integrity check
```

Keep the snapshot off-cluster until the migration is verified.

### 2. Apply the AWS creds Secret

```bash
ansible-playbook -i customers/<env>/k8s.yml playbooks/vault-kms-creds.yml \
  --vault-password-file ~/.config/ansible/<env>-vault-pass
```

Creates `vault-kms-creds` (Opaque) in `smp-secret`. Idempotent.

### 3. Roll out the chart change

Merge `feat/vault-aws-kms-autounseal`, then ArgoCD sync the `vault`
Application for the env. The Vault StatefulSet ConfigMap picks up the
`seal "awskms"` stanza and the pods restart with the AWS env vars.

**The pods come up SEALED** — Vault detects a seal-config change and waits for
an explicit migration command. This is expected.

### 4. Migrate on each pod

For HA Raft, run the migrate-unseal on **every** pod (start with the leader).
Each pod needs the 3 Shamir keys once:

```bash
for POD in vault-0 vault-1 vault-2; do
  for KEY in <shamir-key-1> <shamir-key-2> <shamir-key-3>; do
    kubectl -n smp-secret exec $POD -- vault operator unseal -migrate "$KEY"
  done
done
```

After the 3rd key on a pod, that pod completes the migration and switches to
KMS auto-unseal. Subsequent restarts of that pod auto-unseal with no keys.

### 5. Verify

```bash
kubectl -n smp-secret exec vault-0 -- vault status
# Expect:
#   Seal Type            awskms
#   Recovery Seal Type   shamir
#   Sealed               false
```

Check raft quorum is intact:

```bash
curl -s -H "X-Vault-Token: <root-token>" \
  http://<env-vault-url>:30820/v1/sys/storage/raft/configuration | jq '.data.config.servers'
# 3 voters, one leader=true
```

### 6. Auto-unseal smoke test

```bash
kubectl -n smp-secret delete pod vault-0
kubectl -n smp-secret wait --for=condition=Ready pod vault-0 --timeout=180s
kubectl -n smp-secret exec vault-0 -- vault status   # Sealed=false, no manual unseal
```

### 7. Update docs

The old `vault_unseal_keys` in `vault.yml` are now **recovery keys** — same
values, but their role changed. Update the comment in `vault.yml` and the
env ACCESS doc to say "recovery keys (KMS auto-unseal — break-glass only)".

## Rollback

If a pod will not unseal after the chart change and the migrate command fails:

1. Revert the chart values (remove the `seal "awskms"` stanza), ArgoCD sync.
2. Pods come back up SEALED with the original Shamir config.
3. `vault operator unseal` with the 3 Shamir keys per pod (the pre-migration
   procedure).
4. If raft state itself is damaged: restore the step-1 snapshot with
   `vault operator raft snapshot restore`.

The KMS key is never the single point of failure for the data — the raft
snapshot is the real backup. KMS only wraps the master key.

## Post-rollout

Once all 5 envs are migrated and verified, **rotate the
`vault-autounseal-svc` IAM access key** (the original was shared over Slack):
create a new access key, update `vault_kms_*` in all 5 `vault.yml` files,
re-run `vault-kms-creds.yml` per env, restart Vault pods, then deactivate the
old key in AWS IAM.
