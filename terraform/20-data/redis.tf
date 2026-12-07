# Redis is the job queue. Two nodes in different AZs, automatic failover.

# Attach redis_client to the app nodes (Karpenter, k8s/infrastructure) to let pods reach Redis. Nothing else gets in.
# Rules are exclusive (module default): Terraform removes any rule added by hand.
module "redis_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "6.0.0"

  name            = "${local.name}-redis"
  use_name_prefix = false
  description     = "Redis. 6379 from the redis-client SG only."
  vpc_id          = local.network.vpc_id

  ingress_rules = {
    client = {
      description                  = "Redis from redis-client"
      from_port                    = 6379
      to_port                      = 6379
      referenced_security_group_id = module.redis_client_sg.id
    }
  }
}

module "redis_client_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "6.0.0"

  name            = "${local.name}-redis-client"
  use_name_prefix = false
  description     = "Attach to the app nodes that need Redis."
  vpc_id          = local.network.vpc_id

  egress_rules = {
    redis = {
      description                  = "To Redis"
      from_port                    = 6379
      to_port                      = 6379
      referenced_security_group_id = module.redis_sg.id
    }
  }
}

# AUTH token. Ephemeral value + write-only arguments: it is generated during apply,
# sent to Secrets Manager and ElastiCache, and never written to state or plan files.
# Rotate: bump var.redis_auth_token_version.
ephemeral "random_password" "redis_auth" {
  length = 64
  # ElastiCache AUTH tokens allow only a few punctuation characters; alphanumeric
  # with 64 characters is still ~380 bits of entropy.
  special = false
}

module "redis_auth_secret" {
  source  = "terraform-aws-modules/secrets-manager/aws"
  version = "2.2.0"

  name                    = "${local.name}/redis/auth-token"
  description             = "AUTH token for the ${local.name} Redis replication group."
  kms_key_id              = module.data_kms.key_arn
  recovery_window_in_days = 7

  secret_string_wo         = ephemeral.random_password.redis_auth.result
  secret_string_wo_version = var.redis_auth_token_version
}

# Plain resources: the elasticache module (1.11.2) has no auth_token_wo, so it
# would put the token in state.
resource "aws_elasticache_subnet_group" "this" {
  name       = "${local.name}-redis"
  subnet_ids = local.network.data_subnet_ids
}

# Queue data must never be evicted: the default policy (volatile-lru) could
# silently drop jobs under memory pressure. noeviction makes writes fail loudly instead.
resource "aws_elasticache_parameter_group" "this" {
  name   = "${local.name}-redis7"
  family = "redis7"

  parameter {
    name  = "maxmemory-policy"
    value = "noeviction"
  }
}

resource "aws_elasticache_replication_group" "this" {
  replication_group_id = "${local.name}-redis"
  description          = "${local.name} job queue"

  engine               = "redis"
  engine_version       = "7.1"
  node_type            = var.redis_node_type
  port                 = 6379
  parameter_group_name = aws_elasticache_parameter_group.this.name

  num_cache_clusters         = 2
  automatic_failover_enabled = true
  multi_az_enabled           = true

  subnet_group_name  = aws_elasticache_subnet_group.this.name
  security_group_ids = [module.redis_sg.id]

  at_rest_encryption_enabled = true
  kms_key_id                 = module.data_kms.key_arn
  transit_encryption_enabled = true
  auth_token_wo              = ephemeral.random_password.redis_auth.result
  auth_token_wo_version      = var.redis_auth_token_version

  snapshot_retention_limit   = 7
  snapshot_window            = "01:00-02:00"
  maintenance_window         = "sun:04:30-sun:05:30"
  auto_minor_version_upgrade = true
  apply_immediately          = false
}
