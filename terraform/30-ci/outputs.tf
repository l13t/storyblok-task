output "ecr_api_repository_url" {
  description = "ECR repository URL for the API image."
  value       = module.ecr["api"].repository_url
}

output "ecr_api_repository_arn" {
  description = "ECR repository ARN for the API image."
  value       = module.ecr["api"].repository_arn
}

output "ecr_worker_repository_url" {
  description = "ECR repository URL for the worker image (also runs migrations)."
  value       = module.ecr["worker"].repository_url
}

output "ecr_worker_repository_arn" {
  description = "ECR repository ARN for the worker image."
  value       = module.ecr["worker"].repository_arn
}

output "github_release_role_arn" {
  description = "IAM role assumed by GitHub Actions in the prod environment to publish releases."
  value       = module.github_release_role.arn
}

output "github_plan_role_arn" {
  description = "IAM role assumed by GitHub Actions on pull requests to run terraform plan (read-only)."
  value       = module.github_plan_role.arn
}

output "github_build_role_arn" {
  description = "IAM role assumed by GitHub Actions on main to push images to ECR."
  value       = module.github_build_role.arn
}

output "ecr_manifests_repository_url" {
  description = "ECR repository URL for the release manifests."
  value       = module.ecr["manifests"].repository_url
}

output "ecr_manifests_repository_arn" {
  description = "ECR repository ARN for the release manifests."
  value       = module.ecr["manifests"].repository_arn
}
