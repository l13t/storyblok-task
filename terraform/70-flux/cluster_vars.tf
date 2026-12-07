# Values from other stacks that the manifests need (Flux postBuild substitution).
# No secrets here: the Redis token comes through External Secrets; api and worker
# log in to PostgreSQL with IAM tokens.
resource "kubernetes_config_map_v1" "cluster_vars" {
  metadata {
    name      = "cluster-vars"
    namespace = "flux-system"
  }

  data = {
    AWS_REGION             = var.region
    CLUSTER_NAME           = local.eks.cluster_name
    VPC_ID                 = local.network.vpc_id
    KARPENTER_QUEUE        = local.eks.karpenter_queue_name
    KARPENTER_NODE_ROLE    = local.eks.karpenter_node_role_name
    ENVOY_TARGET_GROUP_ARN = local.edge.envoy_target_group_arn
    API_HOSTNAME           = local.edge.api_hostname
    DB_HOST                = local.data.db_address
    DB_NAME                = local.data.db_name
    DB_SECRET_ARN          = local.data.db_master_secret_arn
    DB_CLIENT_SG           = local.data.db_client_sg_id
    REDIS_HOST             = local.data.redis_primary_endpoint
    REDIS_SECRET_ARN       = local.data.redis_auth_secret_arn
    REDIS_CLIENT_SG        = local.data.redis_client_sg_id
    DATA_CIDR_A            = local.network.data_subnet_cidrs[0]
    DATA_CIDR_B            = local.network.data_subnet_cidrs[1]
    DATA_CIDR_C            = local.network.data_subnet_cidrs[2]
    AMP_ENDPOINT           = local.observability.prometheus_endpoint
    LOKI_BUCKET            = local.observability.logs_bucket_name
    LOG_RETENTION          = "${local.observability.log_retention_days * 24}h"
  }

  depends_on = [helm_release.flux_operator]
}
