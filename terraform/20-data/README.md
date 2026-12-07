# 20-data

The database and the job queue.

## What is inside

- PostgreSQL 16 on RDS, Multi-AZ; RDS creates and stores the password
- Redis (two nodes, automatic failover) as the job queue
- Security groups: only nodes with the `db-client` and `redis-client` groups reach the database and Redis
- One KMS key for the stored data and secrets

**Reads state of:** `10-network`.

The Redis password is never written to Terraform state. To change it, increase `redis_auth_token_version`.
