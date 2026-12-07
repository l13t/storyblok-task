# 50-eks

The Kubernetes cluster.

## What is inside

- EKS 1.36 with a private API. When you change the version, change `kubectl` in `.tool-versions` and `.github/scripts/validate-k8s.sh` too
- Two small fixed node groups: one for the platform, one for Prometheus and Loki (Grafana runs on the platform nodes). Karpenter adds nodes for the application
- EBS CSI driver for the Prometheus and Loki disks
- IAM roles for pods (EKS Pod Identity):
  - api and worker: log in to PostgreSQL with IAM, each only as its own database user
  - migration job: read the database master password
  - platform: Flux, load balancer controller, External Secrets (Redis token only)

**Reads state of:** `10-network`, `20-data`, `30-ci`, `40-edge`.
