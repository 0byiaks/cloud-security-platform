locals {
  ecr_repos = toset(["frontend", "orders", "payments"])
}

resource "aws_ecr_repository" "app" {
  for_each = local.ecr_repos

  name                 = "${local.name_prefix}/${each.key}"
  image_tag_mutability = "IMMUTABLE"

  # Lab only: lets teardown.sh destroy repos that still contain images.
  force_delete = true

  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_lifecycle_policy" "app" {
  for_each = aws_ecr_repository.app

  repository = each.value.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep only the last 10 images"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = 10
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}

# ---------------------------------------------------------------------------
# SBOM bucket: stores the Software Bill of Materials generated for each
# image CI pushes to ECR. Private, encrypted and versioned.
# ---------------------------------------------------------------------------

resource "aws_s3_bucket" "sbom" {
  # Bucket names are global, so the account ID keeps it unique.
  bucket = "${local.name_prefix}-sbom-${data.aws_caller_identity.current.account_id}"

  # Lab only: lets teardown.sh destroy the bucket even if it holds SBOMs.
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "sbom" {
  bucket = aws_s3_bucket.sbom.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "sbom" {
  bucket = aws_s3_bucket.sbom.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "sbom" {
  bucket = aws_s3_bucket.sbom.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}
resource "aws_s3_bucket_lifecycle_configuration" "sbom" {
  bucket = aws_s3_bucket.sbom.id
  rule {
    id     = "expire-old-sboms"
    status = "Enabled"
    filter {}
    expiration {
      days = 90
    }
  }
}