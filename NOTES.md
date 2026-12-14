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