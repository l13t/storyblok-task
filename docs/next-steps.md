# Next steps in detail

The short list is in `design.md`. This file explains the bigger items.

## Own long-term metrics storage: Mimir (or Thanos)

Today Prometheus in the cluster keeps 24 hours of metrics and sends everything to Amazon Managed Prometheus (AMP). AMP stores the metrics and runs the alerts. It is the right start: nothing to run, and a small team gets long-term metrics and alerts on day one.

Move to our own storage when one of these becomes true:

- The AMP bill grows faster than the traffic, or above the cost of running the storage ourselves. AMP charges per sample written and per sample queried, so more services and labels cost more each month.
- We run more than one cluster, for example during a cluster blue/green upgrade, and want one view across them.
- We want metrics, logs and alerts in one place, run the same way.

**Choice: Grafana Mimir.**

- Prometheus already sends metrics with `remote_write`. Only the URL changes; the scrape configs, the canary checks and the alert rules stay as they are.
- Mimir is built like Loki, which we already run: the same parts, the same S3 storage, the same Helm and the same way to operate it. One set of skills for metrics and logs.
- It has its own ruler and Alertmanager, so the alerts move with the metrics. Alertmanager can still send to the SNS topic in `60-observability`.

**Thanos** is the choice if we want the smallest change. A sidecar next to each Prometheus uploads the data to S3, and a query layer reads S3 and the live Prometheus together. Prometheus stays the place where metrics and alerts live. The cost: alerts still run in each Prometheus, and each cluster keeps its own rules.

**What it costs us:**

- More nodes in the `observability` group, an S3 bucket and an IAM role, the same way as for Loki.
- We run and fix the metrics storage ourselves. Upgrades, capacity and broken queries are our work, not AWS's.
- If the cluster has a problem, our own alerts may have a problem too. The load balancer alarms in CloudWatch (`60-observability/alb_alarms.tf`) stay outside the cluster, so the most important alarms still fire.

**How to move without a gap:** send metrics to AMP and Mimir at the same time (two `remote_write` targets) for one retention period. Compare the alerts and dashboards. Then switch the alerts and stop sending to AMP.

## Grafana: single sign-on and access

Today Grafana has one admin user with a random password, and people reach it with a port-forward from the VPN. That is enough for a small team, not for 15 developers.

- Log in with the company identity provider (Google Workspace, Okta or GitHub) through Grafana's OAuth settings. Map groups to roles: platform team Admin, developers Viewer or Editor.
- Put Grafana behind an internal ALB or Envoy route that only the VPN can reach, so no port-forward is needed.
- Add a small PostgreSQL database (or a schema in a separate RDS instance) so users, folders and UI changes survive restarts.
- Alternative: Amazon Managed Grafana. It has AWS IAM Identity Center login built in and nothing to run, but it costs per user, needs Identity Center, and reaches Loki only through a VPC connection.

## Keeping versions current

Review found pins that were behind the latest release (`docs/ai-generation-errors.md`). Tool versions now live in one file (`.tool-versions`, ADR-002). Versions are still pinned in four places, and each drifts on its own:

- Terraform modules and provider constraints (`terraform/*/*.tf`) and the lock files
- Helm chart versions (`k8s/infrastructure/controllers/*.yaml`)
- Tool versions (`.tool-versions`, `.tflint.hcl`, `.pre-commit-config.yaml`), mise and action SHAs in workflows
- Kubernetes version, in `50-eks`, `kubectl` in `.tool-versions` and `validate-k8s.sh`

Renovate covers all of them (`terraform`, `flux`, `asdf` for `.tool-versions`, `github-actions`, `tflint-plugin`, `pre-commit` managers) and opens a pull request per update, which then runs the same checks. Group minor and patch updates per area and merge them weekly; review major updates one by one. Kubernetes upgrades stay a planned task (about 3 times a year), using the cluster blue/green in `design.md`.
