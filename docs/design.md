# CloudNova platform design

Target setup for the CloudNova API and worker, and the way to get there from today without downtime. Code: `terraform/` (8 small stacks, one state each), `k8s/` (what Flux applies), `.github/workflows/`.

## Architecture

![CloudNova target architecture](architecture.png)

- **Network:** one VPC across 3 AZs. Public subnets hold only the ALB and NAT. Pods run in app subnets. RDS and Redis sit in data subnets with no route to the internet.
- **Traffic:** ALB (owned by Terraform) → Envoy Gateway → api. Flagger sets the weights between the live pods (`api-primary`) and the new version (`api`).
- **Compute:** EKS with a private API. Fixed node groups run the platform and the monitoring tools. Karpenter adds app nodes, which alone may reach the database (security groups plus a taint).
- **Data:** RDS PostgreSQL Multi-AZ. api and worker log in with short-lived IAM tokens, each as its own database user. ElastiCache Redis Multi-AZ holds the queue, with TLS and AUTH.
- **Delivery:** GitHub Actions builds images, scans them and pushes them to ECR by digest (tags cannot be overwritten). Then it signs the release (`k8s/` with exact digests) and pushes it to ECR. Flux in the cluster checks the signature and applies it. GitHub never gets access to the cluster.
- **Access:** OIDC only, no stored keys. Separate roles for build, release and `terraform plan`. Every pod that calls AWS has its own role (EKS Pod Identity).
- **Observability:** Prometheus → Amazon Managed Prometheus (storage, alert rules) → SNS. Alloy → Loki → S3 for logs. Grafana (no public endpoint) shows both. ALB alarms in CloudWatch work even when the cluster is down.
- **Scanning:** trivy on images, Terraform and manifests, `tflint`, gitleaks and actionlint on every PR. Tool versions: `.tool-versions`, mise (ADR-002).

## ADR-001: EKS with Flux and Flagger, not ECS

**Context.** CloudNova runs on ECS today, and the team does not run Kubernetes yet. ECS now has a native canary with alarm-based rollback, so moving away from it has to pay for itself.

**Decision.** EKS, with Flux for delivery and Flagger for the canary.

**Why:**

- **Correct canary checks.** Flagger checks Prometheus queries on the new pods only: error rate, p99 latency, restarts, a minimum number of requests. ECS rolls back on CloudWatch alarms, which makes per-version checks and a "too little traffic" rule hard to build.
- **Pull-based delivery.** The cluster pulls signed releases, so the pipeline holds no deploy rights at all. Today's incident started with an admin deploy role.
- **One way to run the worker, migrations and platform tools.** A canary for the worker, migrations that run before the api, External Secrets, Karpenter, Loki: all are standard parts with no custom glue.
- **Room to grow:** more services, and a cluster blue/green for upgrades (see below).

**Consequences we accept:**

- More to run: cluster upgrades about 3 times a year, add-ons, more on-call knowledge. We limit it with managed node groups, Bottlerocket, EKS add-ons and AMP, and we train 2 people first.
- A cost of about $75/month for the control plane, plus nodes for the platform and monitoring.
- A slower start than staying on ECS. The first steps of the migration (state, OIDC, digests, alarms) help today's ECS too, so nothing waits for Kubernetes.

**Rejected:** ECS native canary (simplest; we would choose it with fewer than 2 platform engineers). ECS with CodeDeploy (more parts, weaker checks).

## Blue/green: when and what it takes

The canary is the default. It tests the new version on real traffic, and the incident would only have reached 10% of requests. Blue/green fits where two versions cannot run side by side:

- **Cluster changes** (EKS version, CNI, Karpenter or Envoy major versions): build a second cluster from `50-eks` and `70-flux`, have Flux apply the same release there, and add a second target group on the ALB. Move traffic by weight, keep the old cluster for a week. Cost: a second cluster for a few days, and two copies of those stacks.
- **Breaking API changes:** Flagger blue/green mode. The full new version runs, gets smoke and load tests with no user traffic, then takes 100% at once. Cost: tests we must write, double api pods for 15 minutes, and no gradual exposure.
- **Database engine upgrades:** RDS Blue/Green Deployments, about a minute of downtime at the switch.

It does not help with the schema: old and new code still share one database, so expand/contract stays.

## Observability that would have caught the incident

The release passed `/healthz`, CPU looked normal, and 8% of requests failed. Now:

- **During the canary:** error rate above 2% on the new pods stops the release at 10% of traffic, and the old pods take the traffic back (answer 3).
- **Alerts:** AMP rules page on the 5xx rate, p99 latency, failed jobs and the age of the oldest queued job. A CloudWatch alarm on the ALB 5xx rate works even if the cluster is broken.
- **Logs:** JSON logs in Loki, labelled by version (`app=api` or `api-primary`), so "errors only in the new version" is one query. A Grafana dashboard shows both versions side by side.

## Assumptions

- **Team:** 3–4 platform engineers, about 15 developers. Managed services are preferred to running our own.
- **Budget:** normal SaaS budget. Multi-AZ yes, a second region no.
- **RTO / RPO:** one AZ lost: no outage. Database lost: point-in-time restore, RPO 5 min, RTO 1 h. Region lost: out of scope, rebuild from Terraform and backups in hours.
- **Traffic:** at least ~3 requests per second during release hours, enough for the canary.
- **Queue jobs are idempotent:** they can run twice without harm.

## Three questions

### 1. Migration without downtime

We take the existing parts under control first, then move them one at a time. Each step can be undone.

1. **Stop the incident from repeating; no traffic is touched.** S3 state, OIDC roles instead of keys, ECR with immutable tags and deploy by digest, alarms on the error rate and p99. Remove the old keys and the admin role. This already helps today's ECS.
2. **Take the ClickOps resources under Terraform** with `import` blocks. The plan must show no changes. Add app and data subnets in 3 AZs next to the old ones.
3. **Make the data tier survive an AZ loss, online.** RDS: add the new subnets to its subnet group and turn on Multi-AZ. Redis: add replicas and automatic failover. If the old Redis cannot get encryption, create a new one and move the queue: api writes to the new one, the worker reads both until the old one is empty. Switch the apps to IAM database login while they still run on ECS.
4. **Move traffic.** EKS runs the same images. The new ALB gets a temporary target group with the ECS tasks and splits traffic by weight: 5, 25, 50, 100% to EKS. DNS moves first, while ECS still takes 100%, so the DNS change itself changes nothing. Workers move the same way. ECS stays a week as the way back. No schema changes ship during the move.

**Left out on purpose:** a second region, a service mesh, SQS, KEDA, our own metrics storage, Atlantis or Digger, a staging account. All are next steps, not blockers.

### 2. Rollback with a column rename

A rename in one step breaks the old worker, which still runs during the rollout. So it takes three releases. Each works with the schema before and after it. Example: `customer_ref` → `customer_id`.

| Release | Migration | Code | Safe rollback to |
|---|---|---|---|
| R1 expand | add `customer_id` (nullable, no table rewrite); trigger copies `customer_ref` → `customer_id` on write; backfill in batches | uses `customer_ref` | R0 |
| R2 switch | none | uses `customer_id` | R1 (the trigger keeps the old column current) |
| R3 contract | drop trigger and `customer_ref` | uses `customer_id` | R2 |

- **Rollback is code only.** Migrations run `migrate --expand-only` and never remove anything. `rollback.yml` publishes an earlier release; its migration finds nothing to do.
- **The drop (R3)** is the only step that needs a restore to undo. It ships after R2 is promoted for api and worker and the one-week rollback window is over, with a manual approval.
- **Queue messages follow the same rule:** add fields, never rename in one step. Old and new workers read each other's jobs.
- **No long locks:** migrations set `lock_timeout`, indexes use `CREATE INDEX CONCURRENTLY`, the backfill runs in batches outside the migration job.
- **Order:** Flux runs the migration, then the api canary, then the worker canary. A failed migration stops the release before new code runs.

### 3. Canary signals

Health checks passed during the incident, so the canary checks what users get, **on the new pods only**. At 10% of traffic, 8% errors there is only 0.8% overall and would hide in the total.

| api signal (every 3 min, 10 → 20 → 30 → 50%) | Limit | Why |
|---|---|---|
| Requests to the new pods | ≥ 50 | Without traffic nothing is proven; too few requests fail, not pass |
| Error rate (5xx share) | ≤ 2% | What users see; stops the incident at 10% in about 6 minutes |
| p99 latency | ≤ 1 s | Timeouts and slow queries; the average hides them |
| Container restarts | 0 | Crashes and out-of-memory kills that never return a 5xx |

Two failed checks roll back, so one noisy interval does not reject a good release. The **worker** has no traffic to split: the new version takes jobs from the same queue for 10 minutes. Signals: failed jobs ≤ 5%, restarts 0, and a heartbeat file for a stuck worker. No jobs means no data, which fails.

The numbers come from the app, labelled per pod: the ALB sees only Envoy, and Envoy cannot tell the versions apart. CPU is not a signal: it looked normal during the incident. After promotion the same signals run as alerts, and `rollback.yml` brings back an earlier release.

## Next steps

Atlantis or Digger for Terraform PRs; SQS with a dead-letter queue instead of Redis; KEDA to scale the worker on queue age; single sign-on for Grafana; Renovate for version pins; Redis IAM login; comparing the canary with the live version. Mimir (or Thanos) when AMP gets expensive. Details: `docs/next-steps.md`.
