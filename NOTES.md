### Task 1 — Multi-Instance EC2 Provisioning

I used a single map variable called `instances` to define all five EC2 instances.

Each instance has its own:
- Instance type
- Root volume type
- Root volume size
- SSH key pair

I used Terraform `for_each` to provision instances dynamically rather than creating five separate hardcoded resources.

**Storage configuration:**

Four instances use general-purpose storage, and one instance (`database-server`) uses io2 storage with provisioned IOPS.

**Lifecycle protection:**

I selected `production-db` as the protected instance.

I configured:

`lifecycle { prevent_destroy = true }`

This prevents Terraform from accidentally destroying the protected instance during a normal Terraform destroy or a plan that requires replacement.

I selected this instance because it represents a production-critical workload. Accidental deletion could cause service disruption or data availability issues.

**Outputs:**

I created two outputs:
- `instance_ids`: Instance name mapped to EC2 instance ID.
- `private_ips`: Instance name mapped to private IP address.

### Task 2 — Remote State and Locking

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