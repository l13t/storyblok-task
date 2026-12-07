# 60-observability

Metrics storage, log storage and alerts. They run outside the cluster, so a broken cluster still sends alerts.

## What is inside

- Amazon Managed Prometheus with alert rules (`rules.yaml`)
- Load balancer alarms in CloudWatch
- SNS topic for alerts
- S3 bucket and IAM role for Loki (application logs)
- IAM role for Grafana: read-only queries to Amazon Managed Prometheus

**Reads state of:** `40-edge`, `50-eks`.
