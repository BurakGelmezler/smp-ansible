# AWS test environment — smp-ansible install runbook

Stands up **Rocky Linux 9 EC2 instances** on AWS that match the `basic` or
`advanced` topology, so you can follow [`INSTALL-ORDER.md`](https://github.com/smartmessage/platform-artifacts/blob/main/docs/INSTALL-ORDER.md)
(the **normal online / GHCR** install) by hand and validate the bootstrap chain
(VM → RKE2 → smp-sre → Vault → data → ArgoCD).

> **Scope:** a throwaway test harness. **Online (GHCR)** path only — no air-gap.
> Not for production.

## What it creates

- A VPC + one public subnet + security group (access locked to your IP).
- Rocky 9 instances per `deployment_mode`:
  - **basic** (default): 1 master + 2 workers + 1× postgresql/mongodb/redis/rabbitmq + 1 apigw  (~7 nodes)
  - **advanced**: 3 masters + 3 workers + 3× etcd/postgresql/mongodb/redis/rabbitmq/seaweedfs + 2 apigw (~24 nodes)
- **cloud-init** sets a root password + enables root/password SSH, matching the
  on-prem precondition `vm-bootstrap.yml` expects (it then creates `thor` and
  disables root SSH on the first pass).
- A generated `server_ips.<env>.json` env block that feeds `scripts/inject-inventory.sh`.

## Prerequisites

- `terraform >= 1.5`, AWS credentials (`aws configure` / env vars) with EC2+VPC perms.
- Accept the Rocky Linux AMI terms once if prompted (owner `792107900819`).
- Your public IP and an SSH public key (see `terraform.tfvars.example`).

## Usage

```bash
cd terraform/aws-test
cp terraform.tfvars.example terraform.tfvars   # edit operator_cidr + ssh_public_key
terraform init
terraform apply        # add -var 'deployment_mode=advanced' for HA

# → writes server_ips.awstest.json + prints node IPs + next_steps
```

### Feed the inventory

```bash
# Merge the generated "environments.awstest" block into the repo server_ips.json,
# then generate inventory:
cd ../..
scripts/inject-inventory.sh awstest      # → inventory/awstest/{hosts.yml,k8s.yml}
```

`apigateway` nodes are output separately — `inventory/awstest/apigateway.yml` is
hand-written (the generator only produces `hosts.yml` + `k8s.yml`).

### Run the install

Follow [`INSTALL-ORDER.md`](https://github.com/smartmessage/platform-artifacts/blob/main/docs/INSTALL-ORDER.md) from **Tier 0**.
The first `vm-bootstrap.yml` pass uses root + the password from `terraform.tfvars`:

```bash
ansible-playbook -i inventory/awstest/hosts.yml -i inventory/awstest/k8s.yml \
  playbooks/vm-bootstrap.yml -e ansible_user=root -e "ansible_password=${TF_VAR_root_password}"
```

### Tear down

```bash
cd terraform/aws-test && terraform destroy
```

## AWS-specific caveats (read before advanced)

- **Spot interruptions:** `use_spot=true` is cheapest but a node can vanish
  mid-install. Set `use_spot=false` (on-demand) for a smoother run.
- **kube-vip / keepalived VIPs don't work natively on AWS.** Advanced mode's
  `rke2_vip_enabled` + apigw Keepalived rely on L2 ARP/gratuitous-ARP for a
  floating IP, which a VPC does not provide. For an AWS advanced test you must
  either disable the VIP (`rke2_vip_enabled=false`, single API endpoint) or front
  the masters with an NLB — **basic mode avoids this entirely** (no VIP). Start
  with basic.
- **Public-IP wiring:** nodes use **public IPs** for both Ansible SSH and the
  generated inventory (so you can drive it from your laptop). Intra-cluster
  traffic hairpins through the IGW — fine for a test, not how prod is wired.
- **Cost:** spot, eu-central-1, basic ≈ a handful of t3 instances. Run
  `terraform destroy` when done.
- **Security:** root+password SSH on a public IP is enabled for the bootstrap —
  `operator_cidr` keeps it scoped to you. This is a throwaway env; never use this
  pattern for real hosts.
