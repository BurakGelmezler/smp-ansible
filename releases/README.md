# SMP Ansible — Per-Release Manifests

Each `v<VER>.yml` is a frozen snapshot of component versions for a specific
SmartMessage Platform release. Once committed, a release file is **never
modified** — bug fixes that need the same components get a new patch release
(`v2.14.3.yml`).

Mirror of `platform-artifacts/releases/` — kept in sync because ansible roles
and the mirror pipeline must pin identical versions.

## Files

- `v2.14.2.yml` — SMP 2.14.2 (first managed release)
- *(future)* `v2.14.3.yml`, `v2.15.0.yml`, …

## How it is consumed

Customer group_vars pins the release:

```yaml
# customers/<name>/group_vars/all/main.yml
smp_version: "2.14.2"
```

`roles/common/tasks/main.yml` runs an early `include_vars` that loads
`releases/v{{ smp_version }}.yml` into the fact space. Those values override
anything auto-loaded from `playbooks/group_vars/all/versions.yml` (HEAD
defaults for dev).

Result: **each customer can stay on a different SMP version**. Zurich on
v2.14.2, next customer on v2.14.3 — same repo, same playbooks, different
release manifest.

## Creating a new release

```bash
cp releases/v2.14.2.yml releases/v2.14.3.yml
# edit v2.14.3.yml — bump only what changed (e.g. redis 8.6 -> 8.7)
git add releases/v2.14.3.yml
git commit -m "chore(release): v2.14.3 manifest"
```

To upgrade a customer:
```yaml
# customers/<name>/group_vars/all/main.yml
smp_version: "2.14.3"
```

## Audit: which customer is on which release?

```bash
grep -rn "smp_version:" customers/*/group_vars/
```

## Relationship with platform-artifacts

`platform-artifacts/releases/v<VER>.yml` is the source of truth for the
**bundle pipeline** (what gets mirrored to GitLab Container/Helm/Generic
Package Registry). `smp-ansible/releases/v<VER>.yml` is a **copy** so
ansible tasks can read the same pins without cloning platform-artifacts.

Keep them in sync: every commit to one should have a matching commit to the
other (same version + content).
