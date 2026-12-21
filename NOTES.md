# NOTES — Senior Infrastructure Engineer DevOps Assignment

This document explains the implementation, security decisions, operational workflow, and the answers requested in Tasks 1–5.

---

# 1. Task 1 — Multi-Instance EC2 Provisioning

## Design

The root module passes one map variable named `instances` to the reusable module `modules/ec2-fleet`.

Each map entry describes one instance:

- Instance type
- Root EBS volume type and size
- Optional IOPS for io1/io2
- Key pair name and public key
- Environment and owner tags
- Whether the instance must be protected from destruction

The module uses `for_each`; it does not create five manually written EC2 resource blocks.

The sample has five different instance types, root volume types/sizes, and key pairs. `app-04` uses io1 and `app-05` uses io2. io1/io2 volumes require provisioned IOPS, so the example supplies IOPS.

## Why are there two aws_instance resource blocks?

Terraform lifecycle meta-arguments such as `prevent_destroy` are processed while Terraform builds its resource graph. They cannot be dynamically selected with an expression such as:

```hcl
lifecycle {
  prevent_destroy = each.value.protect_from_destroy
}
```

That is not supported. The module therefore filters the same input map into:

- `local.protected_instances`
- `local.standard_instances`

The protected resource block has a literal `prevent_destroy = true`; the standard block does not. Both are driven by the same single input map. This is the reliable Terraform pattern for per-instance lifecycle protection.

## Which instance is protected and why?

`app-01` is protected. The example treats it as a foundational application node that should not be deleted accidentally during a routine plan/apply. In a real environment, choose the protected instance based on business criticality and recovery design—not merely its name.

Terraform will reject a plan that destroys `app-01` while the protected resource remains in configuration. To intentionally retire it, follow a controlled change process: review dependencies and backups, obtain approval, remove or change the protection in a separately reviewed change, and then destroy it deliberately. Do not casually remove it from the map and expect Terraform to delete it.

`prevent_destroy` is a guardrail, not a backup or an absolute security boundary. It does not protect an object if the resource configuration itself is removed from the configuration. Use AWS backups, IAM controls, change approvals, and monitoring as additional controls.

## Key-pair handling

Terraform creates the AWS EC2 key-pair records from the supplied OpenSSH public keys. The matching private keys are generated and retained by the operator or secure CI secret system. Do not commit private keys or store them in Terraform variables/state.

Generate keys, for example:

```bash
mkdir -p keys
ssh-keygen -t ed25519 -f keys/app-01 -N ""
ssh-keygen -t ed25519 -f keys/app-02 -N ""
ssh-keygen -t ed25519 -f keys/app-03 -N ""
ssh-keygen -t ed25519 -f keys/app-04 -N ""
ssh-keygen -t ed25519 -f keys/app-05 -N ""
```

Paste the `.pub` contents into the corresponding `public_key_openssh` values. Keep the private key files out of Git.

## Tags and outputs

Every instance gets:

- `Name`
- `Environment`
- `Owner`

It also receives common tags such as Project and ManagedBy. Outputs are maps:

```hcl
instance_ids_by_name = {
  app-01 = "i-..."
  app-02 = "i-..."
}

private_ips_by_name = {
  app-01 = "10.x.x.x"
  app-02 = "10.x.x.x"
}
```

The actual values are populated after apply.

## Senior-level production considerations

- Prefer private subnets and Systems Manager Session Manager rather than public SSH.
- Security groups should allow only required application and management traffic.
- IMDSv2 is enforced using `http_tokens = "required"`.
- Root EBS volumes are encrypted.
- Detailed monitoring is enabled; assess the cost before enabling it for a large fleet.
- Use approved AMIs, image scanning, patch management, backup policies, and drift detection.
- Add `ebs_optimized`, instance profiles, backup tags, and organization-wide policy controls where required.
- For production, consider separate environments/accounts and separate state per environment.

---

# 2. Task 2 — Remote State and Locking

## Bootstrap order

A backend cannot create the S3 bucket that it needs in order to store its own state. Therefore, the repository has a separate `bootstrap-state` stack.

First deploy the bootstrap resources with local state:

```bash
cd task1-2-ec2/bootstrap-state
terraform init
terraform fmt -recursive
terraform validate
terraform plan \
  -var="state_bucket_name=your-globally-unique-state-bucket"
terraform apply \
  -var="state_bucket_name=your-globally-unique-state-bucket"
```

The bootstrap creates:

- S3 bucket for state
- S3 versioning
- Default server-side encryption
- S3 public-access block
- Bucket ownership controls
- DynamoDB lock table with `LockID` partition key
- DynamoDB point-in-time recovery and encryption

Copy the output values into `task1-2-ec2/backend.hcl` (copy `backend.hcl.example` first).

Then initialize the EC2 stack:

```bash
cd ../
cp backend.hcl.example backend.hcl
# Edit backend.hcl with the actual bucket name and region.

terraform init -backend-config=backend.hcl -migrate-state
```

`-migrate-state` asks Terraform to copy the existing local state into the configured S3 backend. Back up the local state before migration and verify the remote state after migration.

After initialization:

```bash
terraform fmt -recursive
terraform validate
terraform plan -var-file=terraform.tfvars
terraform apply -var-file=terraform.tfvars
terraform output
```

Do not commit `backend.hcl`, state files, `.terraform/`, or private keys. Backend configuration can contain sensitive infrastructure metadata.

## What happens with local state if two people run apply at the same time?

With local state, each engineer typically has a separate copy of `terraform.tfstate` on their own workstation. There is no shared lock coordinating those two copies.

Both engineers can read an old state snapshot and independently plan changes. They may both try to create or update the same infrastructure. This can cause conflicting operations, duplicate resources, stale state, or one engineer overwriting state changes made by the other when state is later copied around. Local state does not provide team-wide coordination.

## How does S3 + DynamoDB locking prevent this?

Both engineers initialize the same backend key in the same S3 bucket and use the same DynamoDB lock table. Terraform acquires a lock before performing state-changing operations.

- The first operation acquires the lock and proceeds.
- A concurrent operation sees that the state is locked and waits or fails with a lock message.
- When the first operation completes, Terraform releases the lock.
- The next operation can then acquire the lock and continue.

S3 stores the shared state object. Versioning provides recovery points if a state object is overwritten or damaged. Encryption and bucket public-access blocking protect the state at rest and from public exposure.

Important: state locking coordinates Terraform operations using that same backend key. It does not lock unrelated state files, manually executed AWS CLI changes, or a different backend key. State can contain secrets, so tightly restrict S3 and DynamoDB access.

The assignment requests DynamoDB locking, so `dynamodb_table` is configured. Terraform also has native S3 lockfile support in newer releases (`use_lockfile = true`); for a new design, check the current Terraform documentation and your organization standard. Do not remove DynamoDB locking from this assignment implementation unless the requirement is changed.

---

# 3. Task 3 — Multi-Account IAM and Cross-Account Access

## Account A resources

The Terraform uses the `aws.account_a` provider alias and creates:

| Resource | Purpose |
|---|---|
| `group1` | Programmatic/CLI-oriented users |
| `engine` | Member of group1; no console login profile |
| `ci` | Member of group1; no console login profile |
| `group2` | Human users who need console and CLI access |
| `developer-alex` | Member of group2; console login profile |
| `developer-sam` | Member of group2; console login profile |
| `roleA` | Broad AWS administration except IAM |
| `roleB` | Can only assume roleC in Account B |

Group membership is managed with `aws_iam_user_group_membership`.

The group1 policy grants only `sts:AssumeRole` on roleB. roleB's trust policy permits the two named group1 users to assume it. roleB's own permissions policy grants only `sts:AssumeRole` on the exact roleC ARN.

## roleA — administrator except IAM

The roleA inline policy has:

1. An Allow statement for AWS actions (`Action = "*"`, `Resource = "*"`)
2. An explicit Deny for `iam:*`

An explicit Deny overrides an Allow. This prevents roleA from performing IAM API actions, even though the broad Allow statement exists.

In a real organization, consider whether broad administrative access is needed at all. A permission boundary, service control policy, or more narrowly scoped role may be more appropriate. Also note that denying `iam:*` is literal: it blocks IAM operations including creating or passing IAM roles. If a workflow needs a specific IAM-related operation, design and review a narrow exception carefully rather than broadening access casually.

## roleB — only assumes roleC

roleB's identity policy allows exactly:

```json
{
  "Effect": "Allow",
  "Action": "sts:AssumeRole",
  "Resource": "arn:aws:iam::111111111111:role/roleC"
}
```

It has no S3, EC2, ECS, or other service permissions. roleB itself is a broker role used to obtain a role session in Account B.

## Account B roleC trust relationship

roleC's trust policy names the exact roleB ARN as its trusted AWS principal:

```text
arn:aws:iam::000000000000:role/roleB
```

This is deliberately narrower than trusting the whole Account A root principal. The cross-account trust policy is one half of authorization; roleB's identity policy allowing `sts:AssumeRole` is the other half. Both sides must permit the operation.

roleC's permissions policy grants full S3 access only to the named bucket and its objects. Bucket-level and object-level ARNs are different resource forms, so both are included.

## Direct answer 1: Would you give engine and ci IAM users with access keys in production?

No—not as the default production design.

For a CI pipeline running in AWS, I would use an IAM role with short-lived credentials through an identity federation mechanism such as GitHub Actions OIDC, GitLab OIDC, or the CI platform's AWS integration. The role trust policy would restrict the issuer, audience, repository/project, branch or environment claims. The workload receives temporary credentials from AWS STS; there is no long-lived access key to leak or rotate.

For engineers, I would use IAM Identity Center or the organization's federated identity provider, with permission sets and role sessions. This provides centralized lifecycle management, MFA, auditability, and temporary credentials.

If a legacy external system absolutely requires an IAM user access key, treat it as an exception:
- Scope it to the minimum permissions.
- Store it in an approved secrets manager.
- Rotate it on a defined schedule.
- Monitor its use and alert on unusual activity.
- Never put it in source code, images, shell history, or CI logs.
- Have a documented migration plan to federation.

The assignment asks for IAM users, so the code creates `engine` and `ci`, but deliberately does not create access keys.

## Direct answer 2: Why trust roleB's ARN instead of Account A root?

Trusting:

```text
arn:aws:iam::000000000000:root
```

in a role trust policy means the Account A principal is trusted as an account. It does not mean only the root user can assume the role. Account A administrators can potentially authorize other identities in Account A to assume roleC by granting them the required identity permission, subject to other controls.

Trusting:

```text
arn:aws:iam::000000000000:role/roleB
```

limits the trusted principal to that specific role identity. It reduces the chance that another Account A user or role can be granted access to roleC without changing Account B's trust policy.

This is least privilege at the trust boundary. It is still important to protect roleB itself: tightly control who can assume roleB and who can modify its trust and permissions policies.

---

# 4. Task 4 — Least-Privilege CI Policy

The policy is in `task3-4-iam/policies/ci-deploy-policy.json`. Terraform renders the template with the specific ARNs and attaches it directly to the `ci` user.

## What the policy permits

### ECR image push

`ecr:GetAuthorizationToken` requires `Resource: "*"`, because ECR does not support repository-level resource scoping for that authorization-token action.

The actual image push and repository inspection actions are scoped to one repository ARN. The policy does not grant push access to every repository in the account.

### ECS deployment

The CI principal can:
- Register a task definition
- Describe a task definition
- Update and describe one named ECS service

`ecs:RegisterTaskDefinition` uses `Resource: "*"` because task definition registration does not support the same narrow resource-level restriction as service updates. `ecs:UpdateService` and `ecs:DescribeServices` are scoped to the exact service ARN.

The policy also grants `iam:PassRole` only for the two exact task roles used by that service, and only when passed to `ecs-tasks.amazonaws.com`. This is essential because registering a task definition may reference an execution role and an application task role.

### S3 build artifact read

The policy grants `s3:GetObject` and `s3:GetObjectVersion` on objects in one bucket, plus `s3:ListBucket` and `s3:GetBucketLocation` on the bucket ARN.

## What is deliberately excluded and why?

- `ecr:CreateRepository`, `ecr:DeleteRepository`, and repository policy changes: CI should not administer repository infrastructure.
- ECR actions on all repositories: image publishing is restricted to one repository.
- `ecs:CreateService`, `ecs:DeleteService`, `ecs:DeleteCluster`, and cluster administration: the pipeline deploys an existing service; it does not own the cluster lifecycle.
- `ecs:RunTask` and `ecs:ExecuteCommand`: not required for the stated deployment flow.
- `iam:CreateRole`, `iam:AttachRolePolicy`, and `iam:PutRolePolicy`: CI must not create or rewrite IAM permissions.
- Broad `iam:PassRole`: only the exact ECS task roles may be passed to ECS tasks.
- S3 write/delete actions: build artifacts are read-only for this principal.
- `s3:*` and `Resource: "*"`: these would violate the bucket/repository/service scope.

The two `Resource: "*"` cases are intentional service API limitations, not a general wildcard grant. They are paired with narrow action lists. Always validate the final rendered policy with IAM Access Analyzer and a real pipeline test.

## Deployment workflow expected by this policy

1. CI authenticates to AWS using short-lived credentials.
2. CI requests an ECR authorization token.
3. CI pushes an image to the named ECR repository.
4. CI registers a new ECS task definition revision with the new image and the approved task roles.
5. CI updates only the named ECS service to use the new task definition.
6. CI may read build artifacts from the named S3 bucket.

If the pipeline also needs to upload artifacts, write logs, create a task definition file in S3, or inspect other resources, add only the specific required actions and resource ARNs after confirming the need.

---

# 5. Task 5 — Find and Fix the Bug

The supplied code contains two distinct issues.

## Bug 1: Wrong principal ARN in the trust policy

The broken principal was:

```text
arn:aws:iam::000000000000:user/roleB
```

That ARN identifies an IAM **user** named `roleB`. But the assignment says roleB is an IAM **role**. The correct ARN is:

```text
arn:aws:iam::000000000000:role/roleB
```

IAM user ARNs and IAM role ARNs have different resource paths (`user/` versus `role/`). The trust policy must identify the actual role that is calling `sts:AssumeRole`.

The corrected Terraform data source in this project uses the role ARN:

```hcl
data "aws_iam_policy_document" "role_c_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::000000000000:role/roleB"]
    }
  }
}
```

## Bug 2: The S3 permissions policy uses an invalidly broad resource scope for the requirement

The supplied permissions policy grants:

```json
{
  "Effect": "Allow",
  "Action": "s3:*",
  "Resource": "*"
}
```

That grants S3 permissions across all resources the role can reach, not just one named bucket. It violates the requirement that roleC have full access to a single named bucket.

S3 has bucket-level and object-level resources:
- Bucket ARN: `arn:aws:s3:::bucket-name`
- Object ARN: `arn:aws:s3:::bucket-name/*`

The corrected policy scopes bucket-level actions to the bucket ARN and object actions to the object ARN pattern. The Account B roleC policy in `main.tf` demonstrates this separation.

Note: the supplied statement's wildcard policy is not necessarily syntactically invalid JSON or an AWS IAM syntax error. The defect is its authorization scope: it is dangerously broader than the stated one-bucket requirement. Calling this out precisely is important in a senior-level review.

---

# 6. Validation and operational commands

## Terraform formatting and validation

Run in each root stack:

```bash
terraform fmt -recursive
terraform init
terraform validate
terraform plan
```

For the EC2 stack, initialize with the backend config:

```bash
terraform init -backend-config=backend.hcl -migrate-state
terraform plan -var-file=terraform.tfvars
```

For IAM, configure the two AWS CLI profiles first:

```bash
aws configure --profile account-a
aws configure --profile account-b

aws sts get-caller-identity --profile account-a
aws sts get-caller-identity --profile account-b
```

Ensure the caller identities show the expected accounts before running Terraform.

## Cross-account assumption test

After applying Task 3, use an identity allowed to assume roleB:

```bash
aws sts assume-role \
  --profile account-a \
  --role-arn arn:aws:iam::000000000000:role/roleB \
  --role-session-name validate-roleB
```

Use the returned temporary credentials (or configure a named profile with `source_profile` and `role_arn`) to assume roleC:

```bash
aws sts assume-role \
  --profile role-b-session \
  --role-arn arn:aws:iam::111111111111:role/roleC \
  --role-session-name validate-roleC
```

Then verify the role session identity:

```bash
aws sts get-caller-identity --profile role-c-session
```

Test an allowed operation against the configured bucket, then test a denied operation against a different bucket. A correct least-privilege implementation should allow the named bucket and deny unrelated buckets, subject to any other policies or organization controls.

## IAM policy validation

Recommended checks:
- IAM Access Analyzer policy validation
- IAM Policy Simulator for representative actions
- CloudTrail review of `AssumeRole`, ECR, ECS, and S3 API calls
- A negative test proving CI cannot write to the artifact bucket or update a different ECS service
- A negative test proving an unrelated Account A role cannot assume roleC

## State and secrets hygiene

- Protect Terraform state as sensitive data; it may contain resource metadata and sensitive values.
- Enable S3 versioning and encryption; restrict bucket and DynamoDB access.
- Use separate state keys for separate environments/stacks.
- Do not commit `.tfstate`, `.tfstate.backup`, `.terraform/`, `*.tfvars` containing secrets, SSH private keys, or generated credentials.
- Use remote execution/CI with OIDC and short-lived AWS credentials where possible.
- Review `terraform plan` before every production apply.
- Use approvals for production and protected infrastructure changes.
- Run drift detection and policy validation regularly.

---

# 7. Assumptions and implementation boundaries

1. The VPC, subnet, security groups, ECS cluster, ECS service, ECR repository, task execution role, task role, and target S3 bucket are existing resources. This assignment focuses on EC2 provisioning and IAM access control rather than creating a full application platform.
2. Account A and Account B are separate AWS accounts. Provider profiles must authenticate to the correct account.
3. The example account IDs are placeholders and must be replaced.
4. The sample uses the same `target_bucket_name` for roleC's one-bucket access and the CI build-artifact read bucket to keep the sample compact. For a real system, define separate variables and use separate bucket names if these are different data stores.
5. The group2 console login profiles are created with generated initial passwords and `password_reset_required = true`. Terraform does not output the generated password. Follow your organization's secure onboarding procedure.
6. Group2 users are not automatically given an IAM user access key. CLI access should preferably use IAM Identity Center or temporary role credentials.
7. The CI policy includes the minimum documented API actions for the stated deployment path. Some deployment tools may call additional Describe/List APIs; add them only after observing and documenting the actual need.
8. `roleA` trusts Account A's account principal in this example. In production, narrow the roleA trust to specific federated identities or approved roles and enforce MFA/conditions where applicable.
9. A role trust policy alone is not sufficient for cross-account role assumption: the caller also needs an identity policy allowing `sts:AssumeRole`, and organization-level controls must not deny it.
