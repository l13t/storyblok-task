# k8s

Everything that runs in the cluster. Flux applies it.

- `clusters/prod`: the start point and the order: platform, then migration, then api, then worker
- `infrastructure/controllers`: Helm charts of the platform
- `infrastructure/configs`: nodes, gateway, canary checks, Grafana dashboards (`dashboards/`)
- `apps`: the application (api, worker, migration)

Manifests are checked against Kubernetes 1.36, the cluster version (`.github/scripts/validate-k8s.sh`).

Each release is this folder with exact image digests, packed and signed by GitHub Actions and stored in ECR.

## What the application must do

- Serve `/healthz` on port 8080 (api) and Prometheus metrics on port 9090 `/metrics`
- Metrics: `http_requests_total{code}`, `http_request_duration_seconds` (histogram), `jobs_processed_total` (all finished jobs), `jobs_failed_total`, `queue_oldest_job_age_seconds`
- Worker: update the file in `WORKER_HEARTBEAT_FILE` after every queue poll, also when idle
- api and worker: log in to PostgreSQL as `DB_USER` with an IAM token (`DB_AUTH=iam`), over TLS with `verify-full`. Create a new token for each new connection (a token is valid 15 minutes). Use a connection pool: IAM login is slower than a password login.
- Read the Redis token from `/etc/cloudnova/secrets/REDIS_AUTH_TOKEN` each time it opens a connection
- Migration (`migrate --expand-only`): log in as the master user with the password from `DB_MASTER_SECRET_ARN`. Create the app users if they are missing, then give them rights:

  ```sql
  CREATE ROLE api LOGIN;    GRANT rds_iam TO api;     -- only if missing
  CREATE ROLE worker LOGIN; GRANT rds_iam TO worker;  -- only if missing
  GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO api, worker;
  ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO api, worker;
  ```
- Write logs as JSON lines to stdout with a `level` field. Alloy sends them to Loki
- Run as user 10001 with a read-only disk, except `/tmp`

## Grafana

- Part of `kube-prometheus-stack`, on the platform nodes. Open it with a port-forward (see the root `README.md`); there is no ingress.
- Data sources: `prometheus` (in the cluster, default), `amp` (Amazon Managed Prometheus, SigV4 with the `grafana` service account), `loki`.
- Dashboards are JSON files in `infrastructure/configs/dashboards/`. Kustomize turns each into a ConfigMap with the label `grafana_dashboard: "1"` in `monitoring`, and the Grafana sidecar loads it. Changes made in the UI are not saved: edit the JSON.
- Do not write `${...}` in dashboard JSON: Flux replaces it with cluster variables. Use fixed queries.
- No database for Grafana: users and UI changes are lost on restart. Only the admin user exists until single sign-on is added.
