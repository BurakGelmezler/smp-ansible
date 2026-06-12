# =============================================================================
# Topology → node map (driven by deployment_mode)
# =============================================================================
locals {
  # Per-service node counts by mode.
  counts = {
    basic = {
      kube_master = 1
      kube_worker = var.worker_count_basic
      postgresql  = 1
      mongodb     = 1
      redis       = 1
      rabbitmq    = 1
      seaweedfs   = var.basic_enable_seaweedfs ? 1 : 0
      etcd        = var.basic_enable_etcd ? 1 : 0
      apigateway  = 1
    }
    advanced = {
      kube_master = 3
      kube_worker = var.worker_count_advanced
      etcd        = 3
      postgresql  = 3
      mongodb     = 3
      redis       = 3
      rabbitmq    = 3
      seaweedfs   = 3
      apigateway  = 2
    }
  }
  c = local.counts[var.deployment_mode]

  # Per-service metadata: 4-char host code + instance type + root volume.
  svc_meta = {
    kube_master = { code = "kubm", type = var.k8s_master_type, vol = var.k8s_root_gb }
    kube_worker = { code = "kubw", type = var.k8s_worker_type, vol = var.k8s_root_gb }
    etcd        = { code = "etcd", type = var.data_type, vol = var.data_root_gb }
    postgresql  = { code = "psql", type = var.data_type, vol = var.data_root_gb }
    mongodb     = { code = "mong", type = var.data_type, vol = var.data_root_gb }
    redis       = { code = "rdis", type = var.data_type, vol = var.data_root_gb }
    rabbitmq    = { code = "rbmq", type = var.data_type, vol = var.data_root_gb }
    seaweedfs   = { code = "swfs", type = var.data_type, vol = var.data_root_gb }
    apigateway  = { code = "apgw", type = var.apigw_type, vol = 20 }
  }

  # Flatten to a hostname → spec map. Hostname: <env>-x-<code>-<nn> (lowercase).
  nodes = merge([
    for svc, n in local.c : {
      for i in range(n) :
      format("%s-x-%s-%02d", var.env_name, local.svc_meta[svc].code, i + 1) => {
        svc   = svc
        type  = local.svc_meta[svc].type
        vol   = local.svc_meta[svc].vol
        index = i + 1
        role = (
          svc == "postgresql" ? (i == 0 ? "primary" : "replica") :
          svc == "mongodb" ? (i == 0 ? "primary" : "secondary") :
          svc == "redis" ? (i == 0 ? "master" : "slave") :
          svc == "rabbitmq" ? "disc" :
          null
        )
      }
    } if n > 0
  ]...)
}

# =============================================================================
# AMI — latest Rocky Linux 9 base
# =============================================================================
data "aws_ami" "rocky" {
  most_recent = true
  owners      = [var.rocky_ami_owner]

  filter {
    name   = "name"
    values = [var.rocky_ami_name]
  }
  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

# =============================================================================
# Network — VPC + one public subnet (single AZ; simplest for an intra-cluster test)
# =============================================================================
resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "smp-${var.env_name}", project = "smp-aws-test" }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "smp-${var.env_name}", project = "smp-aws-test" }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.this.id
  cidr_block              = var.subnet_cidr
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true
  tags                    = { Name = "smp-${var.env_name}-public", project = "smp-aws-test" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }
  tags = { Name = "smp-${var.env_name}-public", project = "smp-aws-test" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# =============================================================================
# Security group
# =============================================================================
resource "aws_security_group" "smp" {
  name        = "smp-${var.env_name}"
  description = "smp-ansible test env — operator access + intra-cluster"
  vpc_id      = aws_vpc.this.id
  tags        = { Name = "smp-${var.env_name}", project = "smp-aws-test" }

  # Operator access (restricted to your IP). NOTE: root+password SSH is enabled
  # via cloud-init for the bootstrap — keep operator_cidr tight.
  ingress {
    description = "SSH (operator)"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.operator_cidr]
  }
  ingress {
    description = "Kubernetes API (operator kubectl)"
    from_port   = 6443
    to_port     = 6443
    protocol    = "tcp"
    cidr_blocks = [var.operator_cidr]
  }
  ingress {
    description = "HTTP/HTTPS via apigw/ingress (operator)"
    from_port   = 80
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [var.operator_cidr]
  }
  ingress {
    description = "NodePort range (operator)"
    from_port   = 30000
    to_port     = 32767
    protocol    = "tcp"
    cidr_blocks = [var.operator_cidr]
  }

  # Everything within the SG (intra-cluster + data layer + kube).
  ingress {
    description = "intra-SG all"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    self        = true
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# =============================================================================
# SSH key (rocky user fallback; root uses password via cloud-init)
# =============================================================================
resource "aws_key_pair" "this" {
  key_name   = "smp-${var.env_name}"
  public_key = var.ssh_public_key
  tags       = { project = "smp-aws-test" }
}

# =============================================================================
# Instances
# =============================================================================
resource "aws_instance" "node" {
  for_each = local.nodes

  ami                         = data.aws_ami.rocky.id
  instance_type               = each.value.type
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.smp.id]
  key_name                    = aws_key_pair.this.key_name
  associate_public_ip_address = true

  user_data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
    hostname      = each.key
    root_password = var.root_password
  })

  root_block_device {
    volume_size = each.value.vol
    volume_type = "gp3"
  }

  dynamic "instance_market_options" {
    for_each = var.use_spot ? [1] : []
    content {
      market_type = "spot"
      spot_options {
        instance_interruption_behavior = "terminate"
      }
    }
  }

  tags = {
    Name    = each.key
    env     = var.env_name
    svc     = each.value.svc
    role    = each.value.role == null ? "none" : each.value.role
    project = "smp-aws-test"
  }
}
