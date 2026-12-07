# 30-ci

What GitHub Actions needs to build and release.

## What is inside

- ECR repositories for api, worker and release manifests; tags cannot be overwritten
- Build role: push images only
- Release role: publish manifests and read metrics, no cluster access
- Plan role: read-only, for `terraform plan` on pull requests

**Reads state of:** `00-bootstrap`.
