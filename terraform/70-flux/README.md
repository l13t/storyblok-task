# 70-flux

Installs Flux and tells it where the releases are. After that, Flux manages the cluster.

## What is inside

- Flux operator and Flux
- Rule: only manifests signed by our release workflows are accepted
- Values from other stacks that the manifests need (no secrets)

**Reads state of:** `10-network`, `20-data`, `30-ci`, `40-edge`, `50-eks`, `60-observability`.

The cluster API is private: run this stack from the VPN.
