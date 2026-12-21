data "aws_caller_identity" "account_a" {
  provider = aws.account_a
}

data "aws_caller_identity" "account_b" {
  provider = aws.account_b
}

locals {
  account_a_root_arn = "arn:aws:iam::${var.account_a_id}:root"
  role_b_arn         = "arn:aws:iam::${var.account_a_id}:role/roleB"
  role_c_arn         = "arn:aws:iam::${var.account_b_id}:role/roleC"
  ecr_repository_arn = "arn:aws:ecr:${var.aws_region}:${var.account_a_id}:repository/${var.ecr_repository_name}"
  ecs_service_arn    = "arn:aws:ecs:${var.aws_region}:${var.account_a_id}:service/${var.ecs_cluster_name}/${var.ecs_service_name}"
}

# -------- Account A: users and groups --------

resource "aws_iam_group" "group1" {
  provider = aws.account_a
  name     = "group1"
}

resource "aws_iam_group" "group2" {
  provider = aws.account_a
  name     = "group2"
}

resource "aws_iam_user" "engine" {
  provider      = aws.account_a
  name          = "engine"
  force_destroy = false
}

resource "aws_iam_user" "ci" {
  provider      = aws.account_a
  name          = "ci"
  force_destroy = false
}

resource "aws_iam_user" "developer_alex" {
  provider      = aws.account_a
  name          = "developer-alex"
  force_destroy = false
}

resource "aws_iam_user" "developer_sam" {
  provider      = aws.account_a
  name          = "developer-sam"
  force_destroy = false
}

resource "aws_iam_user_group_membership" "group1_members" {
  provider = aws.account_a
  name     = "group1-membership"
  users    = [aws_iam_user.engine.name, aws_iam_user.ci.name]
  groups   = [aws_iam_group.group1.name]
}

resource "aws_iam_user_group_membership" "group2_members" {
  provider = aws.account_a
  name     = "group2-membership"
  users    = [aws_iam_user.developer_alex.name, aws_iam_user.developer_sam.name]
  groups   = [aws_iam_group.group2.name]
}

# group1 users have no IAM console login profile. This group policy allows
# them to request the narrowly-scoped roleB session when required.
data "aws_iam_policy_document" "group1_assume_role_b" {
  statement {
    sid       = "AssumeOnlyRoleB"
    effect    = "Allow"
    actions   = ["sts:AssumeRole"]
    resources = [local.role_b_arn]
  }
}

resource "aws_iam_group_policy" "group1_assume_role_b" {
  provider = aws.account_a
  name     = "assume-roleB-only"
  group    = aws_iam_group.group1.name
  policy   = data.aws_iam_policy_document.group1_assume_role_b.json
}

# group2 users receive console passwords. CLI access can be configured using
# short-lived role credentials / IAM Identity Center; do not create static keys here.
resource "aws_iam_user_login_profile" "developer_alex" {
  provider                = aws.account_a
  user                    = aws_iam_user.developer_alex.name
  password_reset_required = true
  password_length         = 20

  lifecycle {
    ignore_changes = [password_length]
  }
}

resource "aws_iam_user_login_profile" "developer_sam" {
  provider                = aws.account_a
  user                    = aws_iam_user.developer_sam.name
  password_reset_required = true
  password_length         = 20

  lifecycle {
    ignore_changes = [password_length]
  }
}

# roleA: broad AWS administration, with an explicit deny for all IAM API actions.
data "aws_iam_policy_document" "role_a_trust" {
  statement {
    effect = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "AWS"
      identifiers = [local.account_a_root_arn]
    }
  }
}

resource "aws_iam_role" "roleA" {
  provider           = aws.account_a
  name               = "roleA"
  assume_role_policy = data.aws_iam_policy_document.role_a_trust.json
}

data "aws_iam_policy_document" "role_a_admin_except_iam" {
  statement {
    sid       = "AllowAllAWS"
    effect    = "Allow"
    actions   = ["*"]
    resources = ["*"]
  }

  statement {
    sid       = "DenyIAMAdministration"
    effect    = "Deny"
    actions   = ["iam:*"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "role_a_admin_except_iam" {
  provider = aws.account_a
  name     = "admin-except-iam"
  role     = aws_iam_role.roleA.id
  policy   = data.aws_iam_policy_document.role_a_admin_except_iam.json
}

# roleB: its permissions are limited to assuming roleC in Account B.
data "aws_iam_policy_document" "role_b_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "AWS"
      identifiers = [
        aws_iam_user.engine.arn,
        aws_iam_user.ci.arn
      ]
    }
  }
}

resource "aws_iam_role" "roleB" {
  provider           = aws.account_a
  name               = "roleB"
  assume_role_policy = data.aws_iam_policy_document.role_b_trust.json
}

data "aws_iam_policy_document" "role_b_assume_role_c" {
  statement {
    effect    = "Allow"
    actions   = ["sts:AssumeRole"]
    resources = [local.role_c_arn]
  }
}

resource "aws_iam_role_policy" "role_b_assume_role_c" {
  provider = aws.account_a
  name     = "assume-roleC-only"
  role     = aws_iam_role.roleB.id
  policy   = data.aws_iam_policy_document.role_b_assume_role_c.json
}

# -------- Account B: roleC --------

data "aws_iam_policy_document" "role_c_trust" {
  statement {
    sid     = "TrustOnlyRoleBFromAccountA"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = [local.role_b_arn]
    }
  }
}

resource "aws_iam_role" "roleC" {
  provider           = aws.account_b
  name               = "roleC"
  assume_role_policy = data.aws_iam_policy_document.role_c_trust.json
}

data "aws_iam_policy_document" "role_c_bucket_full_access" {
  statement {
    sid       = "BucketLevelActions"
    effect    = "Allow"
    actions   = ["s3:*"]
    resources = ["arn:aws:s3:::${var.target_bucket_name}"]
  }

  statement {
    sid       = "ObjectLevelActions"
    effect    = "Allow"
    actions   = ["s3:*"]
    resources = ["arn:aws:s3:::${var.target_bucket_name}/*"]
  }
}

resource "aws_iam_role_policy" "role_c_bucket_full_access" {
  provider = aws.account_b
  name     = "full-access-to-one-bucket"
  role     = aws_iam_role.roleC.id
  policy   = data.aws_iam_policy_document.role_c_bucket_full_access.json
}

# -------- Task 4: CI custom least-privilege policy in Account A --------

resource "aws_iam_policy" "ci_deploy" {
  provider    = aws.account_a
  name        = "ci-ecr-ecs-artifact-readonly"
  description = "Push to one ECR repo, update one ECS service, and read one build-artifact bucket."
  policy = templatefile("${path.module}/policies/ci-deploy-policy.json", {
    region                    = var.aws_region
    account_id                = var.account_a_id
    ecr_repository_name       = var.ecr_repository_name
    ecr_repository_arn        = local.ecr_repository_arn
    ecs_cluster_name          = var.ecs_cluster_name
    ecs_service_name          = var.ecs_service_name
    ecs_service_arn           = local.ecs_service_arn
    ecs_task_execution_role_arn = var.ecs_task_execution_role_arn
    ecs_task_role_arn         = var.ecs_task_role_arn
    artifact_bucket_name      = var.target_bucket_name
  })
}

resource "aws_iam_user_policy_attachment" "ci_deploy" {
  provider   = aws.account_a
  user       = aws_iam_user.ci.name
  policy_arn = aws_iam_policy.ci_deploy.arn
}
