variable "project" {
  description = "Project identifier used for resource naming and tagging."
  type        = string
}

variable "environment" {
  description = "Deployment environment, such as lab, staging, or production."
  type        = string
}

variable "region" {
  description = "AWS region where resources will be deployed."
  type        = string
}

variable "vpc_cidr" {
  description = "IPv4 CIDR block assigned to the VPC."
  type        = string
}

variable "azs" {
  description = "Availability zones where the public and private subnets are created."
  type        = list(string)
}

variable "private_subnet_cidrs" {
  description = "IPv4 CIDR blocks assigned to the private subnets, one per availability zone."
  type        = list(string)
}

variable "public_subnet_cidrs" {
  description = "IPv4 CIDR blocks assigned to the public subnets, one per availability zone."
  type        = list(string)
}

variable "name_prefix" {
  description = "Name used for the EKS cluster and related resources."
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes version for the EKS control plane."
  type        = string
}

variable "cluster_endpoint_public_access_cidrs" {
  description = "IPv4 CIDR blocks allowed to access the public EKS API endpoint."
  type        = list(string)
}

variable "instance_type" {
  description = "EC2 instance type used by the EKS managed node group."
  type        = string
}

variable "min_size" {
  description = "Minimum number of nodes in the EKS managed node group."
  type        = number
}

variable "desired_size" {
  description = "Desired number of nodes in the EKS managed node group."
  type        = number
}

variable "max_size" {
  description = "Maximum number of nodes in the EKS managed node group."
  type        = number
}

variable "github_repo" {
  description = "GitHub repository allowed to assume the GitHub Actions rotate role, in the immutable OIDC subject form owner@ownerId/name@repoId."
  type        = string
}

variable "github_branch" {
  description = "Branch whose workflows are allowed to assume the GitHub Actions rotate role."
  type        = string
}
