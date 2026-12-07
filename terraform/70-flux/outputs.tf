output "flux_namespace" {
  description = "Namespace where Flux runs."
  value       = helm_release.flux_operator.namespace
}
