# Amazon Managed Prometheus keeps metrics and evaluates alerts outside the cluster, so
# a broken cluster still pages. Prometheus inside the cluster scrapes and remote-writes here.
module "prometheus" {
  source  = "terraform-aws-modules/managed-service-prometheus/aws"
  version = "4.3.1"

  workspace_alias = local.name

  alert_manager_definition = templatefile("${path.module}/alertmanager.yaml.tftpl", {
    topic_arn = module.alerts.topic_arn
    region    = var.region
  })

  rule_group_namespaces = {
    cloudnova = {
      name = "cloudnova"
      data = file("${path.module}/rules.yaml")
    }
  }
}

# Prometheus in the cluster may only write metrics.
module "prometheus_identity" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "2.12.0"

  name            = "${local.name}-prometheus"
  use_name_prefix = false
  description     = "Prometheus: write metrics to Amazon Managed Prometheus."

  attach_custom_policy = true
  policy_statements = [{
    sid       = "RemoteWrite"
    actions   = ["aps:RemoteWrite"]
    resources = [module.prometheus.workspace_arn]
  }]

  associations = {
    this = {
      cluster_name    = local.eks.cluster_name
      namespace       = "monitoring"
      service_account = "prometheus"
    }
  }
}

# Grafana in the cluster may only read metrics.
module "grafana_identity" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "2.12.0"

  name            = "${local.name}-grafana"
  use_name_prefix = false
  description     = "Grafana: query metrics in Amazon Managed Prometheus."

  attach_custom_policy = true
  policy_statements = [{
    sid       = "Query"
    actions   = ["aps:QueryMetrics", "aps:GetSeries", "aps:GetLabels", "aps:GetMetricMetadata"]
    resources = [module.prometheus.workspace_arn]
  }]

  associations = {
    this = {
      cluster_name    = local.eks.cluster_name
      namespace       = "monitoring"
      service_account = "grafana"
    }
  }
}
