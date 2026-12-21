## Multi-Instance EC2 Provisioning

### 1. Objective

Provision five EC2 instances using a reusable Terraform module.

All five instances are configured through one map variable named `instances`.

### 2. Instance Configuration

| Instance | Instance Type | Volume Type | Size | Key Pair |
|---|---|---|---|---|
| app-server-01 | t3.micro | gp3 | 20 GB | dev-key-01 |
| app-server-02 | t3.small | gp2 | 30 GB | dev-key-02 |
| app-server-03 | t3.medium | io1 | 50 GB | dev-key-03 |
| app-server-04 | t3.large | gp3 | 40 GB | dev-key-04 |
| app-server-05 | t3.xlarge | io2 | 100 GB | dev-key-05 |

### 3. Single Input Variable

The instances map contains all EC2 configuration details.

Terraform uses for_each to create instances dynamically.

Benefits:
- Avoids five separate hardcoded resource blocks.
- Makes the module reusable.
- Makes instance configuration easier to maintain.
- Allows adding or removing instances through configuration.

### 4. EBS Volume Configuration

Different root volume types are configured:

- gp2: General-purpose SSD.
- gp3: General-purpose SSD with configurable performance.
- io1: Provisioned IOPS SSD.
- io2: Higher durability Provisioned IOPS SSD.

The io1 and io2 volumes have IOPS explicitly configured.

All root volumes are encrypted.

### 5. Lifecycle Protection

Protected instance: app-server-05.

Reason:

This instance represents an important application server.
Accidental deletion could cause application downtime and
business impact.

Therefore, Terraform uses:

lifecycle {
  prevent_destroy = true
}

This prevents Terraform from destroying the protected instance
during normal Terraform operations.

Note: Removing the entire protected resource configuration can
remove this protection. Keep the resource block in configuration
and use additional AWS IAM controls and backups for protection.

### 6. Tagging

Every EC2 instance receives:

- Name
- Environment
- Owner

These tags help with:
- Resource identification.
- Cost allocation.
- Environment separation.
- Operational ownership.

### 7. Outputs

Two output maps are created:

1. instance_ids: Instance name mapped to instance ID.
2. private_ips: Instance name mapped to private IP.

These outputs can be consumed by other Terraform modules.

### 8. Security

- Root EBS volumes are encrypted.
- Existing approved key pairs are used.
- Security groups should follow least privilege.
- EC2 instances should use private subnets where possible.
- Use IAM roles instead of hardcoded AWS credentials.
- Store Terraform state securely in an encrypted S3 backend.
- Enable state locking using S3 lockfiles.

### 9. Scalability

To provision another EC2 instance, add one entry to the
instances map.

No additional EC2 resource block is required.

### 10. Important Terraform Concepts

- Modules
- Variables
- Object and map data types
- for_each
- Conditional filtering
- Dynamic resource provisioning
- Lifecycle management
- Outputs
- Resource tagging

## Task 2 — Remote State and Locking

Initially, Terraform stores its state locally in `terraform.tfstate`.

If two engineers run Terraform apply simultaneously using independent local state files, Terraform cannot coordinate their operations. Both engineers might attempt to modify the same infrastructure, causing conflicting resource changes, duplicate resources or inconsistent state.

To address this, I configured an S3 backend for centralized remote state storage and a DynamoDB table for state locking.

**S3 responsibilities:**
- Stores Terraform state centrally.
- Allows authorized team members to access shared state.
- Supports versioning for state recovery.
- Supports server-side encryption.

**DynamoDB responsibilities:**
- Provides a lock mechanism during Terraform operations.
- Prevents simultaneous state modifications.
- Prevents multiple engineers from modifying the same state concurrently.

When one engineer runs Terraform apply, Terraform acquires the state lock. Another engineer attempting a conflicting operation cannot acquire the same lock until it is released.

This helps prevent concurrent state modifications and reduces the risk of infrastructure inconsistencies.

## Task 3 — Multi-Account IAM and Cross-Account Access

**1. Would I provide engine and ci IAM users with access keys in production?**

I would avoid long-lived IAM user access keys in a real production environment wherever possible.

For human engineers, I would prefer AWS IAM Identity Center with federated access and temporary credentials.

For CI/CD pipelines, I would prefer OIDC federation between the CI/CD platform and AWS IAM roles.

This eliminates the need to store long-lived AWS access keys in pipeline secrets and reduces the risk of credential exposure.

If IAM users are unavoidable for legacy systems, I would apply strict least-privilege permissions, credential rotation, monitoring and secure secret storage.

**2. Why trust roleB's specific ARN instead of the entire Account A root?**

If roleC trusts the entire Account A root principal, Account A principals may be able to assume roleC if they are separately granted permission to call `sts:AssumeRole`.

Trusting roleB's specific ARN restricts the trust relationship to that particular IAM role.

This follows the principle of least privilege and reduces the risk of unauthorized cross-account access.

The source principal must still have permission to call `sts:AssumeRole`, and applicable SCPs, permission boundaries and explicit denies must also be considered.

## Task 4 — Least-Privilege IAM Policy

I created a custom IAM policy for the CI user instead of attaching broad managed policies such as PowerUserAccess or AdministratorAccess.

**Permissions included:**

1. ECR authentication and Docker image push permissions, restricted to the `devops-app` repository.
2. ECS task definition registration and description permissions.
3. ECS service update and description permissions, restricted to the `devops-service`.
4. IAM PassRole permissions restricted to the two required ECS task roles.
5. S3 ListBucket and GetObject permissions for the build artifacts bucket.

**Permissions deliberately excluded:**

- EC2 permissions: The pipeline does not provision or manage EC2 instances.
- IAM administration: The pipeline does not need to create or modify IAM users, groups, policies or roles.
- S3 write and delete permissions: The pipeline only needs to read existing build artifacts.
- ECR repository administration: The pipeline does not need to create, delete or modify repository settings.
- ECS cluster administration: The pipeline only needs to deploy to the specified service.
- AdministratorAccess: Broad administrative permissions are unnecessary and increase security risks.

I followed the principle of least privilege by granting only the permissions necessary for the defined CI/CD workflow.

Some ECS task-definition APIs require wildcard resource scope. Where AWS supports resource-level restrictions, these should be applied and validated against the service authorization reference.

## Task 5 — Find and Fix the Bug

I identified two issues in the original Terraform configuration.

**Bug 1: Incorrect IAM principal ARN**

The original trust policy used:

`arn:aws:iam::000000000000:user/roleB`

This ARN refers to an IAM user, but roleB is an IAM role.

Therefore, the principal did not represent the intended IAM identity.

I corrected it to:

`arn:aws:iam::000000000000:role/roleB`

Now roleC trusts the intended role from Account A.

**Bug 2: Overly permissive S3 permissions**

The original permissions policy used:

- `s3:*`
- `Resource = "*"`

This grants unnecessarily broad S3 access instead of restricting access to the required bucket.

I corrected the permissions by separating bucket-level and object-level resources.

Bucket-level permissions use:

`arn:aws:s3:::company-cross-account-data`

Object-level permissions use:

`arn:aws:s3:::company-cross-account-data/*`

I also restricted the actions to the required S3 operations.

This ensures roleC receives access only to the designated S3 bucket rather than every bucket in the account. 

### Validation and execution commands
Before submitting the assignment, validate all Terraform configurations.
## Task 1 — EC2
`
terraform init
terraform fmt -recursive
terraform validate
terraform plan
terraform apply
`

#Verify:
`terraform output instance_ids
terraform output private_ips`


#Verify instances in AWS:
`aws ec2 describe-instances \
  --query 'Reservations[*].Instances[*].[InstanceId,InstanceType,PrivateIpAddress,State.Name]'`


##Task 2 — Remote state
`terraform init -backend-config=backend.hcl
terraform state list
terraform plan`


#Check S3:
`aws s3 ls s3://my-company-terraform-state-123456/`


#Check DynamoDB:
`aws dynamodb describe-table \
  --table-name terraform-state-lock`


## Task 3 — IAM
#Verify users:
`aws iam list-users`


#Verify groups:
`aws iam list-groups`


#Verify roles:
`aws iam list-roles \
  --query 'Roles[*].RoleName'`


#Test cross-account access:
`aws sts get-caller-identity`


Then assume roleB and roleC in sequence and verify the resulting identity.
##Task 4 — IAM policy
#Validate the JSON:
`python -m json.tool ci-policy.json`


#Simulate selected IAM permissions:
`aws iam simulate-principal-policy \
  --policy-source-arn arn:aws:iam::000000000000:user/ci \
  --action-names ecr:PutImage \
  --resource-arns arn:aws:ecr:ap-south-1:000000000000:repository/devops-app`


##Task 5 — Terraform bug fix
`terraform fmt
terraform validate
terraform plan`


Test the role assumption and S3 access with temporary credentials.
