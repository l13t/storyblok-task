# PostgreSQL 16, Multi-AZ.
#
# Migration note: the existing DB is single-AZ. Switching multi_az to true
# creates a standby from a snapshot and has a short failover-like I/O pause,
# so apply_immediately = false defers it to the maintenance window we pick
# (see the migration plan). It is not applied mid-day.

# Attach db_client to the app nodes (Karpenter, k8s/infrastructure) to let pods reach PostgreSQL. Nothing else gets in.
# Rules are exclusive (module default): Terraform removes any rule added by hand.
module "db_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "6.0.0"

  name            = "${local.name}-db"
  use_name_prefix = false
  description     = "PostgreSQL. 5432 from the db-client SG only."
  vpc_id          = local.network.vpc_id

  ingress_rules = {
    client = {
      description                  = "PostgreSQL from db-client"
      from_port                    = 5432
      to_port                      = 5432
      referenced_security_group_id = module.db_client_sg.id
    }
  }
}

module "db_client_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "6.0.0"

  name            = "${local.name}-db-client"
  use_name_prefix = false
  description     = "Attach to the app nodes that need PostgreSQL."
  vpc_id          = local.network.vpc_id

  egress_rules = {
    db = {
      description                  = "To PostgreSQL"
      from_port                    = 5432
      to_port                      = 5432
      referenced_security_group_id = module.db_sg.id
    }
  }
}

module "db" {
  source  = "terraform-aws-modules/rds/aws"
  version = "7.2.2"

  identifier     = local.name
  engine         = "postgres"
  engine_version = "16" # major only; minor versions come from auto_minor_version_upgrade
  family         = "postgres16"
  instance_class = var.db_instance_class

  db_name  = var.db_name
  username = "cloudnova_admin"
  port     = 5432
  # RDS creates and rotates the master password in Secrets Manager. It never
  # appears in Terraform state.
  manage_master_user_password   = true
  master_user_secret_kms_key_id = module.data_kms.key_arn

  # api and worker log in with IAM tokens. The master password is used only by the
  # migration job and for break-glass.
  iam_database_authentication_enabled = true

  allocated_storage     = var.db_allocated_storage
  max_allocated_storage = var.db_max_allocated_storage
  storage_type          = "gp3"
  storage_encrypted     = true
  kms_key_id            = module.data_kms.key_arn

  multi_az               = true
  create_db_subnet_group = true
  subnet_ids             = local.network.data_subnet_ids
  vpc_security_group_ids = [module.db_sg.id]
  publicly_accessible    = false

  parameters = [
    # Reject any non-TLS connection.
    { name = "rds.force_ssl", value = "1" },
    # Log slow queries (> 1s) and schema changes; helps tie incidents to migrations.
    { name = "log_min_duration_statement", value = "1000" },
    { name = "log_statement", value = "ddl" },
  ]

  backup_retention_period = 14
  backup_window           = "02:00-03:00"
  maintenance_window      = "sun:03:30-sun:04:30"
  copy_tags_to_snapshot   = true
  deletion_protection     = true
  skip_final_snapshot     = false

  auto_minor_version_upgrade = true
  apply_immediately          = false # changes (incl. Multi-AZ) wait for the maintenance window

  performance_insights_enabled          = true
  performance_insights_kms_key_id       = module.data_kms.key_arn
  performance_insights_retention_period = 7

  create_monitoring_role = var.db_enhanced_monitoring_interval > 0
  monitoring_interval    = var.db_enhanced_monitoring_interval
  monitoring_role_name   = "${local.name}-rds-monitoring"

  enabled_cloudwatch_logs_exports = ["postgresql", "upgrade"]
}
