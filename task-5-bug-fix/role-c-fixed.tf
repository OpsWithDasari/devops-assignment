
variable "bucket_name" {
  type    = string
  default = "company-cross-account-data"
}

# Correct trust policy

data "aws_iam_policy_document" "roleC_trust" {

  statement {

    effect = "Allow"

    actions = [
      "sts:AssumeRole"
    ]

    principals {
      type = "AWS"

      identifiers = [
        "arn:aws:iam::000000000000:role/roleB"
      ]
    }
  }
}

# Create roleC

resource "aws_iam_role" "roleC" {

  name = "roleC"

  assume_role_policy = data.aws_iam_policy_document.roleC_trust.json
}

# Correct S3 permissions

resource "aws_iam_role_policy" "roleC_s3" {

  name = "roleC-s3-access"

  role = aws_iam_role.roleC.id

  policy = jsonencode({

    Version = "2012-10-17"

    Statement = [

      {
        Effect = "Allow"

        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]

        Resource = "arn:aws:s3:::${var.bucket_name}"
      },

      {
        Effect = "Allow"

        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject"
        ]

        Resource = "arn:aws:s3:::${var.bucket_name}/*"
      }

    ]
  })
}
