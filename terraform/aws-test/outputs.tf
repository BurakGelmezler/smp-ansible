# =============================================================================
# Build the server_ips.json env block from the provisioned instances
# (consumed by scripts/inject-inventory.sh — see README).
# =============================================================================
locals {
  _masters      = [for h, n in local.nodes : { hostname = h, ip = aws_instance.node[h].public_ip } if n.svc == "kube_master"]
  _workers      = [for h, n in local.nodes : { hostname = h, ip = aws_instance.node[h].public_ip } if n.svc == "kube_worker"]
  _first_master = [for h, n in local.nodes : h if n.svc == "kube_master"][0]

  # Data services that carry a per-node role.
  _roled = ["postgresql", "mongodb", "redis", "rabbitmq"]
  _data_roled = {
    for svc in local._roled : svc => [
      for h, n in local.nodes : { hostname = h, ip = aws_instance.node[h].public_ip, role = n.role } if n.svc == svc
    ]
  }
  # Data services without a role.
  _plain = ["etcd", "seaweedfs"]
  _data_plain = {
    for svc in local._plain : svc => [
      for h, n in local.nodes : { hostname = h, ip = aws_instance.node[h].public_ip } if n.svc == svc
    ]
  }

  server_ips = {
    global_vars = { timezone = "Europe/Istanbul" }
    environments = {
      (var.env_name) = {
        connection = {
          ansible_user            = "root"
          ansible_password        = var.root_password
          ansible_become_password = var.root_password
        }
        kubernetes = {
          control_plane_endpoint = "${aws_instance.node[local._first_master].public_ip}:6443"
          masters                = local._masters
          workers                = local._workers
        }
        data_layer = {
          etcd       = local._data_plain["etcd"]
          postgresql = local._data_roled["postgresql"]
          mongodb    = local._data_roled["mongodb"]
          redis      = local._data_roled["redis"]
          rabbitmq   = local._data_roled["rabbitmq"]
          seaweedfs  = local._data_plain["seaweedfs"]
        }
      }
    }
  }
}

# Write the env block next to this module so you can merge it into the repo's
# server_ips.json (or point inject-inventory at it). Compact JSON is valid input.
resource "local_file" "server_ips" {
  filename        = "${path.module}/server_ips.${var.env_name}.json"
  content         = jsonencode(local.server_ips)
  file_permission = "0600"
}

# =============================================================================
# Human-facing outputs
# =============================================================================
output "ami_id" {
  description = "Resolved Rocky Linux 9 AMI"
  value       = data.aws_ami.rocky.id
}

output "node_public_ips" {
  description = "hostname → public IP for every provisioned node"
  value       = { for h, n in local.nodes : h => aws_instance.node[h].public_ip }
}

output "apigateway_nodes" {
  description = "API gateway nodes (inventory/<env>/apigateway.yml is hand-written — see README)"
  value       = { for h, n in local.nodes : h => aws_instance.node[h].public_ip if n.svc == "apigateway" }
}

output "control_plane_endpoint" {
  value = "${aws_instance.node[local._first_master].public_ip}:6443"
}

output "server_ips_file" {
  description = "Generated server_ips env block"
  value       = local_file.server_ips.filename
}

output "next_steps" {
  value = <<-EOT

    1. Merge the generated env block into the repo's server_ips.json:
         ${local_file.server_ips.filename}
       (copy its "environments.${var.env_name}" into ../../server_ips.json)
    2. Generate inventory:
         cd ../.. && scripts/inject-inventory.sh ${var.env_name}
    3. (Tier 0) SSH reachability — root + password:
         ansible -i inventory/${var.env_name}/hosts.yml all -m ping \
           -e ansible_user=root -e 'ansible_password=<root_password>'
    4. Follow docs/INSTALL-ORDER.md (online/GHCR) from Tier 0.
       deployment_mode is auto-derived from node counts (this run: ${var.deployment_mode}).

    NOTE: apigateway nodes are output separately — inventory/${var.env_name}/apigateway.yml
    is hand-written (inject-inventory.sh only generates hosts.yml + k8s.yml).
  EOT
}
