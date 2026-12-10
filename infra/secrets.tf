resource "random_password" "orders_db" {
  length  = 32
  special = false
}

resource "random_password" "payments_db" {
  length  = 32
  special = false
}

resource "aws_secretsmanager_secret" "orders_db" {
  name        = "csp/lab/orders/db-password"
  description = "Database password for the orders service."
}

resource "aws_secretsmanager_secret_version" "orders_db" {
  secret_id     = aws_secretsmanager_secret.orders_db.id
  secret_string = random_password.orders_db.result
}

resource "aws_secretsmanager_secret" "payments_db" {
  name        = "csp/lab/payments/db-password"
  description = "Database password for the payments service."
}

resource "aws_secretsmanager_secret_version" "payments_db" {
  secret_id     = aws_secretsmanager_secret.payments_db.id
  secret_string = random_password.payments_db.result
}

data "aws_iam_policy_document" "external_secrets_assume_role" {
  statement {
    actions = [
      "sts:AssumeRole",
      "sts:TagSession",
    ]

    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "external_secrets" {
  name               = "${var.name_prefix}-external-secrets"
  assume_role_policy = data.aws_iam_policy_document.external_secrets_assume_role.json
}

data "aws_iam_policy_document" "external_secrets_read_secrets" {
  statement {
    actions = [
      "secretsmanager:DescribeSecret",
      "secretsmanager:GetSecretValue",
    ]

    resources = [
      aws_secretsmanager_secret.orders_db.arn,
      aws_secretsmanager_secret.payments_db.arn,
    ]
  }
}

resource "aws_iam_role_policy" "external_secrets_read_secrets" {
  name   = "${var.name_prefix}-read-app-secrets"
  role   = aws_iam_role.external_secrets.id
  policy = data.aws_iam_policy_document.external_secrets_read_secrets.json
}

resource "aws_eks_pod_identity_association" "external_secrets" {
  cluster_name    = module.eks.cluster_name
  namespace       = "external-secrets"
  service_account = "external-secrets"
  role_arn        = aws_iam_role.external_secrets.arn
}