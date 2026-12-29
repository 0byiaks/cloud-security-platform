output "vpc_id" {
  description = "ID of the VPC."
  value       = module.vpc.vpc_id
}

output "private_subnet_ids" {
  description = "IDs of the private subnets."
  value       = module.vpc.private_subnets
}

output "public_subnet_ids" {
  description = "IDs of the public subnets."
  value       = module.vpc.public_subnets
}

output "cluster_name" {
  description = "Name of the EKS cluster."
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "API endpoint of the EKS cluster."
  value       = module.eks.cluster_endpoint
}

output "cluster_security_group_id" {
  description = "Security group ID associated with the EKS control plane."
  value       = module.eks.cluster_security_group_id
}

output "external_secrets_role_arn" {
  description = "IAM role ARN associated with the External Secrets service account."
  value       = aws_iam_role.external_secrets.arn
}
output "orders_db_secret_arn" {
  description = "ARN of the AWS Secrets Manager secret for the orders database."
  value       = aws_secretsmanager_secret.app_db["orders"].arn
}
output "payments_db_secret_arn" {
  description = "ARN of the AWS Secrets Manager secret for the payments database."
  value       = aws_secretsmanager_secret.app_db["payments"].arn
}
output "gha_rotate_role_arn" {
  description = "IAM role ARN assumed by GitHub Actions to rotate secrets."
  value       = aws_iam_role.gha_rotate.arn
}

output "ecr_repository_urls" {
  description = "ECR repository URLs for each app."
  value       = { for k, r in aws_ecr_repository.app : k => r.repository_url }
}

output "gha_ecr_push_role_arn" {
  description = "IAM role ARN assumed by GitHub Actions to push images to ECR."
  value       = aws_iam_role.gha_ecr_push.arn
}

output "sbom_bucket_name" {
  description = "S3 bucket where image SBOMs are stored."
  value       = aws_s3_bucket.sbom.bucket
}
