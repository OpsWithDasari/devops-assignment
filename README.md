# Senior Infrastructure Engineer — DevOps Assignment

This repository implements Tasks 1–5 using Terraform and AWS IAM.

## Repository layout

```text
devops-assignment/
├── task1-2-ec2/
│   ├── bootstrap-state/       # Create S3 state bucket and DynamoDB lock table first
│   ├── modules/ec2-fleet/     # Reusable EC2 fleet module
│   ├── backend.hcl.example
│   ├── main.tf
│   ├── variables.tf
│   ├── terraform.tfvars.example
│   └── outputs.tf
├── task3-4-iam/
│   ├── main.tf                # Account A and Account B IAM resources
│   ├── variables.tf
│   ├── terraform.tfvars.example
│   ├── policies/ci-deploy-policy.json
│   └── outputs.tf
└── NOTES.md                   # Detailed explanation, decisions, and operations
```

## Prerequisites

- Terraform >= 1.5
- AWS CLI v2
- AWS credentials/profile with permissions to create the resources
- Two AWS accounts for Tasks 3–5
- Five public SSH keys for the EC2 key pairs

## Important safety notes

1. Review every account ID, region, bucket name, repository name, cluster/service name, and IAM role ARN before applying.
2. The account IDs in the assignment are placeholders. Replace them with real account IDs.
3. The examples deliberately do not create IAM access keys. For production, prefer workload identity/OIDC, IAM Identity Center, or role-based temporary credentials.
4. The EC2 fleet module marks `app-01` as protected using `prevent_destroy`. Terraform will refuse to destroy it while that lifecycle rule remains in configuration. Removing the instance from the input map will therefore fail safely.
5. The bootstrap stack has a local state file because it creates the remote backend itself. Store and protect that initial state carefully, then migrate the application stack to S3.
6. DynamoDB-based state locking is included because the assignment explicitly requests it. For new Terraform designs, evaluate Terraform's native S3 lockfile support as well.

## Quick start

See `NOTES.md` for the full ordered procedure. In short:

1. Deploy `task1-2-ec2/bootstrap-state`.
2. Copy the created bucket and table names into `task1-2-ec2/backend.hcl`.
3. Run `terraform init -migrate-state` in `task1-2-ec2`.
4. Review and apply the EC2 fleet.
5. Configure AWS CLI profiles for Account A and Account B.
6. Run `task3-4-iam` with the account IDs and deployment resource ARNs filled in.
7. Validate IAM policies and cross-account role assumption before using them in a pipeline.
