# Ansible Control Node Bootstrap (GHCR-only / air-gapped install)

**Audience:** operator starting a fresh SMP install where the only external reach is
`ghcr.io/smartmessage` (or a customer Harbor). Captures the 2026-06 AWS `awstest`
validation learnings.

## Where ansible runs from

**Do NOT assume the operator's laptop can be the control node.** On a Windows
(esp. ARM64) box, `ansible-core` does not install cleanly (the `cryptography` wheel
needs a Rust toolchain; `jq` and a real `python3` are often missing — the Store
`python3` stub breaks `inject-inventory.sh`). Ansible's controller is also not
supported on Windows.

**Bootstrap the control node ON ONE OF THE TARGET HOSTS instead** — it is the same
network as the rest (reaches every node by its **private** IP), already Rocky 9, and
only needs a few packages. This is the realistic customer-side model (a control host
inside the install network).

**Which host? Prefer the Kubernetes MASTER (`kube_master[0]`) or a dedicated internal
jump host — NOT the apigateway node.** The `apigateway` host is frequently placed in a
**DMZ** at customer sites, isolated from the data-layer / Kubernetes subnets, so it
often CANNOT reach the other nodes' private IPs. The master sits in the internal
network and reaches everything. (In a flat lab VPC like `awstest` either works; the
master is the safe default.) Whatever host you pick, it must have SSH to every node's
private IP and egress to GHCR (+ an OS mirror for its own `dnf install` of ansible).

## Steps (control node = master, or any internal host with reach to all nodes)

```bash
# 0. From your laptop: SSH to the chosen control host — master or internal jump host
#    (operator_cidr must allow :22). Key auth — the install SSH key is authorized on
#    every node (cloud-init / golden image). Avoid apigateway if it may be DMZ-isolated.
ssh -i ~/.ssh/<install_key> root@<control_host_public_ip>

# 1. Tooling (Rocky 9 AppStream — host needs egress OR a mirror for THIS step):
dnf install -y ansible-core git jq sshpass

# 2. The install SSH key must be ON the control node so ansible can reach the
#    other nodes by private IP:
#    (scp from laptop) scp -i ~/.ssh/<key> ~/.ssh/<key> root@<apgw>:/root/.ssh/<key>
chmod 600 /root/.ssh/<install_key>

# 3. Clone smp-ansible (private repo → PAT). main carries the GHCR-only fixes.
git clone https://x-access-token:<GHCR_PAT>@github.com/smartmessage/smp-ansible.git
cd smp-ansible
ansible-galaxy collection install -r requirements.yml   # galaxy.ansible.com (or a mirror)

# 4. Build customers/<env>/ inventory with PRIVATE IPs + key auth:
#      data.yml / k8s.yml / apigateway.yml  → ansible_host = <private ip>,
#                                             ansible_ssh_private_key_file = /root/.ssh/<key>
#      group_vars/all/main.yml              → use_internal_mirror: true,
#                                             artifact_base_url / image_registry: ghcr.io/smartmessage,
#                                             artifact_registry_password: <PAT>,
#                                             os_mirror_base, dns_servers, smp_version, ...
#    (inject-inventory.sh needs a real python3 + jq; on a clean Rocky host both exist.)

# 5. Sanity — every node answers from the control node:
ansible -i customers/<env>/data.yml -i customers/<env>/k8s.yml \
        -i customers/<env>/apigateway.yml all -m ping
```

## Install order from here (then hand off to the cluster)

The **first install is K8s, run from this control node** — it must come up before
`smp-sre` can be deployed into it:

```bash
# Tier 0-1 — K8s (RKE2) from the control node
ansible-playbook -i customers/<env>/k8s.yml playbooks/kubernetes.yml
```

Then `smp-sre` (Vault + tooling) is installed INTO the cluster, and the **rest of
the install (data layer, etc.) continues from the smp-sre pod** — which already sits
inside the network with kubectl + the same inventory. See `docs/komutlar.md` and the
platform-artifacts `INSTALL-ORDER.md` for the full tier sequence.

## Gotchas found in awstest (2026-06)

- **`os_mirror_base` is pinned to `""` in `playbooks/group_vars/all/registries.yml`**,
  which OVERRIDES inventory `group_vars` (playbook group_vars > inventory group_vars).
  To point OS packages at a mirror, pass it as an **extra-var** (highest precedence):
  `-e os_mirror_base=https://<rocky-mirror>/rocky/9`. (A connected node without it
  just uses its own repos — `common` now warns instead of failing.)
- **`smp_version` must be set** (`-e smp_version=2.14.5` or in group_vars), else the
  common role falls back to an older release manifest (`releases/v2.14.2.yml`) and
  `ghcr-pull` requests the wrong tags. Set it to the release whose artifacts are in GHCR.
- Worker join: `rke2_vip_address` = the master's **private** IP (public hairpin TLS
  stalls inside the VPC).
