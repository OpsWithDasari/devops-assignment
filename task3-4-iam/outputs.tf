output "role_b_arn" {
  description = "Account A role that can assume roleC."
  value       = aws_iam_role.roleB.arn
}

output "role_c_arn" {
  description = "Account B role trusted by roleB only."
  value       = aws_iam_role.roleC.arn
}

output "ci_policy_arn" {
  description = "Custom least-privilege policy attached to the ci IAM user."
  value       = aws_iam_policy.ci_deploy.arn
}

output "iam_user_names" {
  value = {
    group1 = [aws_iam_user.engine.name, aws_iam_user.ci.name]
    group2 = [aws_iam_user.developer_alex.name, aws_iam_user.developer_sam.name]
  }
}
