project     = "csp"
environment = "lab"
region      = "eu-west-2"

vpc_cidr = "10.0.0.0/16"

azs = [
  "eu-west-2a",
  "eu-west-2b",
]

private_subnet_cidrs = [
  "10.0.0.0/19",
  "10.0.32.0/19",
]

public_subnet_cidrs = [
  "10.0.96.0/24",
  "10.0.97.0/24",
]

name_prefix        = "csp-lab-eks"
kubernetes_version = "1.37"

cluster_endpoint_public_access_cidrs = [
  "84.65.109.150/32",
]

instance_type = "t3.medium"
min_size      = 1
desired_size  = 2
max_size      = 3

github_repo   = "0byiaks@110993470/cloud-security-platform@1483756295"
github_branch = "main"
