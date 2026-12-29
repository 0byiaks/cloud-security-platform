# The GitHub Actions OIDC identity provider was created manually in IAM,
# so it is looked up here rather than managed by Terraform.
data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}

# Shared trust policy: only workflows on the main branch of this repo can
# assume the GitHub Actions roles below.
data "aws_iam_policy_document" "gha_main_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${var.github_repo}:ref:refs/heads/${var.github_branch}"]
    }
  }
}

resource "aws_iam_role" "gha_rotate" {
  name                 = "${local.name_prefix}-gha-rotate-role"
  description          = "Assumed by GitHub Actions to trigger secret rotation. Cannot read secret values."
  assume_role_policy   = data.aws_iam_policy_document.gha_main_trust.json
  max_session_duration = 3600
}

data "aws_iam_policy_document" "gha_rotate" {
  # ListSecrets returns metadata only (names, tags, rotation info), never
  # values. It does not support resource-level permissions, so it needs "*".
  statement {
    sid       = "ListSecrets"
    actions   = ["secretsmanager:ListSecrets"]
    resources = ["*"]
  }

  # Any secret under csp/lab/ in this account and region, but only if it
  # is tagged RotateOnLeak = "true".
  statement {
    sid     = "RotateAppSecrets"
    actions = ["secretsmanager:RotateSecret"]
    resources = [
      "arn:aws:secretsmanager:${var.region}:${data.aws_caller_identity.current.account_id}:secret:${var.project}/${var.environment}/*",
    ]

    condition {
      test     = "StringEquals"
      variable = "secretsmanager:ResourceTag/RotateOnLeak"
      values   = ["true"]
    }
  }

  # RotateSecret calls the rotation Lambda using the caller's credentials,
  # so the caller also needs InvokeFunction, scoped to the rotator only.
  statement {
    sid       = "InvokeRotatorLambda"
    actions   = ["lambda:InvokeFunction"]
    resources = [aws_lambda_function.rotator.arn]
  }

  # Explicit deny so this role can never read secret values, even if a
  # broader policy is attached to it later.
  statement {
    sid    = "NeverReadSecretValues"
    effect = "Deny"
    actions = [
      "secretsmanager:GetSecretValue",
      "secretsmanager:BatchGetSecretValue",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "gha_rotate" {
  name   = "${local.name_prefix}-gha-rotate-only"
  role   = aws_iam_role.gha_rotate.id
  policy = data.aws_iam_policy_document.gha_rotate.json
}

# ---------------------------------------------------------------------------
# ECR push role: lets CI build and push images to the app repositories.
# Separate from the rotate role so each role has a single job.
# ---------------------------------------------------------------------------

resource "aws_iam_role" "gha_ecr_push" {
  name                 = "${local.name_prefix}-gha-ecr-push-role"
  description          = "Assumed by GitHub Actions to push images to the app ECR repositories."
  assume_role_policy   = data.aws_iam_policy_document.gha_main_trust.json
  max_session_duration = 3600
}

data "aws_iam_policy_document" "gha_ecr_push" {
  # Needed for `docker login`. It does not support resource-level
  # permissions, so it needs "*".
  statement {
    sid       = "EcrLogin"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  # Push images to the three app repositories only.
  statement {
    sid = "PushToAppRepos"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:InitiateLayerUpload",
      "ecr:UploadLayerPart",
      "ecr:CompleteLayerUpload",
      "ecr:PutImage",
      "ecr:BatchGetImage",
    ]
    resources = [for r in aws_ecr_repository.app : r.arn]
  }

  # Upload SBOM files to the SBOM bucket. Write only: no read, list or delete.
  statement {
    sid       = "UploadSboms"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.sbom.arn}/*"]
  }
}

resource "aws_iam_role_policy" "gha_ecr_push" {
  name   = "${local.name_prefix}-gha-ecr-push-only"
  role   = aws_iam_role.gha_ecr_push.id
  policy = data.aws_iam_policy_document.gha_ecr_push.json
}
