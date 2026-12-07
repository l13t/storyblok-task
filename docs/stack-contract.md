# Stack contract

Terraform is split into small root stacks. Each stack has its own state and its own `backend.tf`. Stacks read each other only through `data "terraform_remote_state"` and only the outputs listed here. Apply order follows the numeric prefix.

## Conventions (all stacks)

- Terraform `>= 1.10` (S3 native lockfile); 20-data needs `>= 1.11.1`. Provider `hashicorp/aws ~> 6.75`.
- Kubernetes `1.36` (`50-eks` `var.kubernetes_version`); `kubectl` in `.tool-versions` and `.github/scripts/validate-k8s.sh` use the same version.
- Tool versions (Terraform, tflint and the rest) only in `.tool-versions`; CI installs them with mise (`docs/adr-002-tool-versions.md`). `tflint-ruleset-aws` in `.tflint.hcl`.
- Region `eu-central-1` via `variable "region"` (default `eu-central-1`).
- Name prefix: `local.name = "cloudnova-prod"`.
- Provider `default_tags`: `Project = "cloudnova"`, `Environment = "prod"`, `ManagedBy = "terraform"`, `Stack = "<dir name>"`.
- Files per stack: `versions.tf` (terraform + provider), `backend.tf` (full `backend "s3"` block), `variables.tf`, `outputs.tf`, `remote_state.tf` (only if the stack reads others), and one file per function (`security_group.tf`, `service.tf`, `iam_<role>.tf`, `alarms.tf`, ...). No `main.tf` catch-all.
- `backend.tf` per stack (literal values; backend blocks cannot use variables):
    ```hcl
    terraform {
      backend "s3" {
        bucket       = "cloudnova-prod-tfstate"
        key          = "<stack-dir>/terraform.tfstate"
        region       = "eu-central-1"
        encrypt      = true
        kms_key_id   = "alias/cloudnova-prod-tfstate"
        use_lockfile = true
      }
    }
    ```
- `remote_state.tf` reads with `backend = "s3"`, `config = { bucket = var.state_bucket, key = "<other>/terraform.tfstate", region = var.region }`. `variable "state_bucket"` default `cloudnova-prod-tfstate`.
- Public modules from `terraform-aws-modules` wherever they fit, pinned to an exact version. No own module tree. A plain resource needs a reason:

    | Plain resource                                           | Reason                                                              |
    | -------------------------------------------------------- | ------------------------------------------------------------------- |
    | State bucket and its KMS key (00)                        | need `prevent_destroy`; a module call cannot set `lifecycle`        |
    | GitHub OIDC provider (00)                                | the module always pins thumbprints                                  |
    | Redis replication, subnet and parameter groups (20)      | the module has no `auth_token_wo`, so the token would land in state |
    | Flux Helm releases and the `cluster-vars` ConfigMap (70) | no module exists for them                                           |

- Module defaults we must override (a missing line here breaks production, and `validate` does not see it):
    - `iam-role` with `source_trust_policy_documents`, not `enable_github_oidc`: the shortcut has a weaker `aud` check.
- Every `variable` and `output` has `description` and `type` (tflint recommended preset).
- Must pass: `terraform fmt -check`, `terraform init -backend=false && terraform validate`, `tflint` (repo-root `.tflint.hcl`), `trivy config` with no HIGH/CRITICAL. Justified ignores only inline as `#trivy:ignore:AVD-AWS-XXXX` with a one-line reason.
- Account id: `data "aws_caller_identity" "current" {}`. Never hardcode.

## Fixed names

| Thing                 | Name                                                                                  |
| --------------------- | ------------------------------------------------------------------------------------- |
| EKS cluster           | `cloudnova-prod`                                                                      |
| Application namespace | `cloudnova`                                                                           |
| Deployments           | `api`, `worker`; Flagger adds `api-primary`, `worker-primary` (these serve live work) |
| ECR repos             | `cloudnova/api`, `cloudnova/worker` (also runs migrations), `cloudnova/manifests`     |
| GitHub repo           | `variable "github_repository"` default `cloudnova/platform`                           |
| GitHub variables      | `AWS_BUILD_ROLE_ARN`, `AWS_RELEASE_ROLE_ARN`, `AWS_PLAN_ROLE_ARN`, `AMP_ENDPOINT`     |

The application rules (ports, metrics, files) are in `k8s/README.md`.

## Outputs per stack

### 00-bootstrap (local state on first apply, then `terraform init -migrate-state`)

- `state_bucket_name` (string), `state_bucket_arn` (string), `state_kms_key_arn` (string)
- `github_oidc_provider_arn` (string)

### 10-network

- `vpc_id`, `vpc_cidr` (string); `azs` (list(string), 3 AZs)
- `public_subnet_ids`, `app_subnet_ids`, `data_subnet_ids` (list(string))
- `app_subnet_cidrs`, `data_subnet_cidrs` (list(string))
- `vpc_endpoints_sg_id` (string). The only SG network owns; ingress 443 from `app_subnet_cidrs`.

## Security group ownership

Each SG and all of its rules live in one stack. No stack adds rules to another stack's SG. Only nodes of the `app` Karpenter pool carry the client SGs, and only application pods may run there.

| SG                          | Stack      | Rules                                                                   |
| --------------------------- | ---------- | ----------------------------------------------------------------------- |
| `vpc_endpoints`             | 10-network | ingress 443 from app subnet CIDRs                                       |
| `db`, `redis`               | 20-data    | ingress 5432 / 6379 from the matching client SG                         |
| `db-client`, `redis-client` | 20-data    | egress to `db` / `redis`; attached only to app nodes                    |
| `alb`                       | 40-edge    | ingress 443/80 from internet; egress 8080 and 19003 to app subnet CIDRs |
| EKS nodes                   | 50-eks     | ingress 8080 and 19003 from `alb`; egress to everything                 |

Between pods, NetworkPolicy decides (default deny in `cloudnova`).

### 20-data (reads 10-network)

- `db_address` (string), `db_port` (number), `db_name` (string), `db_master_secret_arn` (string, RDS-managed `manage_master_user_password`)
- `redis_primary_endpoint` (string), `redis_port` (number), `redis_auth_secret_arn` (string)
- `db_resource_id` (string; for `rds-db:connect` policies)
- `data_kms_key_arn` (string; External Secrets and the migration job need `kms:Decrypt` on it)
- `db_client_sg_id`, `redis_client_sg_id` (string; attached to app nodes)

### 30-ci (reads 00-bootstrap)

- `ecr_api_repository_url`, `ecr_api_repository_arn`, `ecr_worker_repository_url`, `ecr_worker_repository_arn`, `ecr_manifests_repository_url`, `ecr_manifests_repository_arn` (string)
- `github_build_role_arn` (string; trust `<sub_prefix>:ref:refs/heads/main`; ECR push only)
- `github_release_role_arn` (string; trust `<sub_prefix>:environment:prod`; publish manifests, query metrics)
- `github_plan_role_arn` (string; trust `<sub_prefix>:pull_request`; read-only + state read + lockfile write)
- `<sub_prefix>` = `var.github_oidc_sub_prefix`, default `repo:<github_repository>` (set it for repos on GitHub's ID-based subject format)

### 40-edge (reads 10-network)

- `alb_arn_suffix`, `alb_dns_name`, `alb_sg_id`, `envoy_target_group_arn`, `envoy_target_group_arn_suffix`, `api_hostname` (string)

### 50-eks (reads 10, 20, 30, 40)

- `cluster_name`, `cluster_endpoint`, `cluster_ca_data`, `karpenter_queue_name`, `karpenter_node_role_name` (string)

### 60-observability (reads 40, 50)

- `alerts_topic_arn`, `prometheus_workspace_arn`, `prometheus_endpoint`, `logs_bucket_name` (string); `log_retention_days` (number)

### 70-flux (reads 10, 20, 30, 40, 50, 60)

- `flux_namespace` (string)
