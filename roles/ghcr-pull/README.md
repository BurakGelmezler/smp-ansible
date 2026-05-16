# ghcr-pull

Pulls a single file from a **GHCR OCI artifact** using `curl` + GHCR's Docker
Registry HTTP V2 API. Replacement for `get_url` against the legacy GitLab
Generic Package Registry.

No `oras` CLI required — works with curl + python3 (both present on Rocky 9
default install). Avoids the chicken-egg of bootstrapping `oras` over an
airgap.

## How the platform-artifacts pipeline lays out artifacts

`smartmessage/platform-artifacts` repo's `mirror-bundle.yml` workflow runs
`scripts/lib.sh::mirror::push` which calls `oras push` for every upstream
binary:

```
ghcr.io/smartmessage/<package>:<version>
  artifactType: application/vnd.smartmessage.generic.v1
  layers[0]: <filename>:application/octet-stream
```

So e.g. `ghcr.io/smartmessage/node_exporter:1.10.2` contains a single layer
named `node_exporter-1.10.2.linux-amd64.tar.gz`.

This role does the inverse: fetch the manifest, extract layer digest, GET the
blob, write to `ghcr_dest`.

## Usage

From any other role that needs to pull a binary:

```yaml
- name: Pull etcd tarball from GHCR
  ansible.builtin.include_role:
    name: ghcr-pull
  vars:
    ghcr_pkg: "etcd"
    ghcr_version: "v{{ etcd_version }}"
    ghcr_dest: "/tmp/etcd.tar.gz"
    ghcr_mode: "0644"

- name: Pull mongodb RPM
  ansible.builtin.include_role:
    name: ghcr-pull
  vars:
    ghcr_pkg: "mongodb-org-server"
    ghcr_version: "8.0.21-1"
    ghcr_dest: "/tmp/mongodb-org-server.rpm"
```

## Variables

| Var | Required | Default | Description |
|---|---|---|---|
| `ghcr_pkg` | yes | — | Package name (becomes `<artifact_base_url>/<pkg>`) |
| `ghcr_version` | yes | — | Version tag |
| `ghcr_dest` | yes | — | Local destination path |
| `ghcr_repo` | no | `ghcr_pkg` | Override path under `artifact_base_url` |
| `ghcr_force` | no | `false` | Force re-download even if dest exists |
| `ghcr_mode` | no | `0644` | File mode |
| `ghcr_owner` | no | `root` | File owner |
| `ghcr_group` | no | `root` | File group |
| `ghcr_layer_index` | no | `0` | Pick a specific layer (multi-layer artifacts) |

## Global vars consumed

| Var | Required | Notes |
|---|---|---|
| `artifact_base_url` | yes | `ghcr.io/smartmessage` (set in `playbooks/group_vars/all/registries.yml`) |
| `gitlab_deploy_token` | private pkgs | GitHub PAT with `read:packages` scope. Variable name retained for backward compat across roles — value is a GitHub PAT. Empty token works for public packages. |

## Idempotency

Skips download if `ghcr_dest` already exists, unless `ghcr_force=true`.
Atomic write via `<dest>.tmp.<pid>` + `mv -f`.

## Airgap customer override

Customer overrides `artifact_base_url` to their own Harbor / Nexus /
local-OCI mirror in `customers/<env>/group_vars/all/main.yml`:

```yaml
artifact_base_url: "harbor.customer.local/smp"
```

This role's curl URLs then automatically point at the customer registry.
Auth: customer provides their own PAT/credentials via `gitlab_deploy_token`
(legacy var name).
