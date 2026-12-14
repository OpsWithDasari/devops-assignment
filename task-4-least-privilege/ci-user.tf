
resource "aws_iam_policy" "ci_policy" {

  name = "ci-deployment-policy"

  description = "Least privilege permissions for CI/CD pipeline"

  policy = file("${path.module}/ci-policy.json")
}

resource "aws_iam_user_policy_attachment" "ci_attachment" {

  user       = "ci"
  policy_arn = aws_iam_policy.ci_policy.arn
}
