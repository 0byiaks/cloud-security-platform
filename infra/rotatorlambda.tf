data "aws_iam_policy_document" "rotator_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

data "aws_caller_identity" "current" {}

resource "aws_iam_role" "rotator" {
  name               = "${var.name_prefix}-rotator-role"
  assume_role_policy = data.aws_iam_policy_document.rotator_trust.json
}

resource "aws_iam_role_policy_attachment" "rotator_basic_execution" {
  role       = aws_iam_role.rotator.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_lambda_function" "rotator" {
  function_name    = "${var.name_prefix}-rotator"
  role             = aws_iam_role.rotator.arn
  runtime          = "python3.12"
  handler          = "lambda_function.lambda_handler"
  filename         = "${path.module}/../lambda/rotator/rotator.zip"
  source_code_hash = filebase64sha256("${path.module}/../lambda/rotator/rotator.zip")
  timeout          = 30

  depends_on = [
    aws_iam_role_policy_attachment.rotator_basic_execution,
    aws_iam_role_policy.rotator_policy,
  ]
}

resource "aws_lambda_permission" "rotation" {
  for_each = {
    orders = {
      statement_id = "AllowSecretsManagerOrdersRotation"
      source_arn   = aws_secretsmanager_secret.orders_db.arn
    }
    payments = {
      statement_id = "AllowSecretsManagerPaymentsRotation"
      source_arn   = aws_secretsmanager_secret.payments_db.arn
    }
  }

  statement_id   = each.value.statement_id
  action         = "lambda:InvokeFunction"
  function_name  = aws_lambda_function.rotator.function_name
  principal      = "secretsmanager.amazonaws.com"
  source_account = data.aws_caller_identity.current.account_id
  source_arn     = each.value.source_arn
}

data "aws_iam_policy_document" "rotator_policy" {
  statement {
    actions = [
      "secretsmanager:UpdateSecretVersionStage",
      "secretsmanager:GetSecretValue",
      "secretsmanager:PutSecretValue",
      "secretsmanager:DescribeSecret",
    ]
    resources = [
      aws_secretsmanager_secret.orders_db.arn,
      aws_secretsmanager_secret.payments_db.arn,
    ]
  }

  statement {
    sid       = "GeneratePassword"
    actions   = ["secretsmanager:GetRandomPassword"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "rotator_policy" {
  name   = "${var.name_prefix}-rotator-policy"
  role   = aws_iam_role.rotator.id
  policy = data.aws_iam_policy_document.rotator_policy.json
}

resource "aws_secretsmanager_secret_rotation" "rotation" {
  for_each = {
    orders   = aws_secretsmanager_secret.orders_db.id
    payments = aws_secretsmanager_secret.payments_db.id
  }

  secret_id           = each.value
  rotation_lambda_arn = aws_lambda_function.rotator.arn
  rotate_immediately  = false

  rotation_rules {
    schedule_expression = "rate(4 hours)"
  }

  depends_on = [aws_lambda_permission.rotation]
}

resource "aws_cloudwatch_log_group" "rotator" {
  name              = "/aws/lambda/${var.name_prefix}-rotator"
  retention_in_days = 14
}