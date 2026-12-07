# Installs Flux and points it at the manifests in ECR. After this, Flux manages
# everything in the cluster and Terraform does not touch workloads.
resource "helm_release" "flux_operator" {
  name             = "flux-operator"
  namespace        = "flux-system"
  create_namespace = true
  repository       = "oci://ghcr.io/controlplaneio-fluxcd/charts"
  chart            = "flux-operator"
  version          = "0.64.0"
}

resource "helm_release" "flux_instance" {
  name       = "flux"
  namespace  = "flux-system"
  repository = "oci://ghcr.io/controlplaneio-fluxcd/charts"
  chart      = "flux-instance"
  version    = "0.64.0"

  values = [yamlencode({
    instance = {
      distribution = { version = "2.10.1" }
      components   = ["source-controller", "kustomize-controller", "helm-controller", "notification-controller"]
      cluster      = { type = "aws", networkPolicy = true }
      sync = {
        kind     = "OCIRepository"
        provider = "aws" # ECR login with Pod Identity, no stored credentials
        url      = "oci://${local.ci.ecr_manifests_repository_url}"
        ref      = "latest" # replaced by the semver patch below
        path     = "clusters/prod"
        interval = "1m"
      }
      kustomize = {
        patches = [{
          target = { kind = "OCIRepository", name = "flux-system" }
          patch = yamlencode([
            # Tags are immutable, so each release has a new version. Flux takes the newest.
            { op = "replace", path = "/spec/ref", value = { semver = ">=1.0.0" } },
            # Only manifests signed by our release workflows on main are accepted.
            { op = "add", path = "/spec/verify", value = {
              provider = "cosign"
              matchOIDCIdentity = [{
                issuer  = "^https://token\\.actions\\.githubusercontent\\.com$"
                subject = "^https://github\\.com/${var.github_repository}/\\.github/workflows/(deploy|rollback)\\.yml@refs/heads/main$"
              }]
            } },
          ])
        }]
      }
    }
  })]

  depends_on = [helm_release.flux_operator]
}
