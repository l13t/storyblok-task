# Public ALB in front of the cluster. Terraform owns it, so it outlives cluster changes
# and one listener can move traffic from ECS to EKS by weight during the migration.
# The AWS Load Balancer Controller only registers Envoy pods in the target group.
#trivy:ignore:AVD-AWS-0053 Public API: the ALB must be internet-facing
module "alb" {
  source  = "terraform-aws-modules/alb/aws"
  version = "10.5.1"

  name               = local.name
  load_balancer_type = "application"
  internal           = false
  vpc_id             = local.network.vpc_id
  subnets            = local.network.public_subnet_ids

  drop_invalid_header_fields = true
  enable_deletion_protection = true

  access_logs = {
    bucket = module.alb_logs_bucket.s3_bucket_id
    prefix = "alb"
  }

  security_group_name            = "${local.name}-alb"
  security_group_use_name_prefix = false
  security_group_description     = "Public ALB. Ingress 443/80 from internet; egress to Envoy in app subnets."
  security_group_ingress_rules = {
    https = {
      description = "HTTPS from internet"
      from_port   = 443
      to_port     = 443
      cidr_ipv4   = "0.0.0.0/0"
    }
    http = {
      description = "HTTP from internet (redirect to HTTPS)"
      from_port   = 80
      to_port     = 80
      cidr_ipv4   = "0.0.0.0/0"
    }
  }

  # 8080: traffic to Envoy. 19003: Envoy readiness check.
  security_group_egress_rules = { for pair in setproduct(local.network.app_subnet_cidrs, [8080, 19003]) : "${pair[0]}-${pair[1]}" => {
    description = "Envoy pods in ${pair[0]}"
    from_port   = pair[1]
    to_port     = pair[1]
    cidr_ipv4   = pair[0]
  } }

  target_groups = {
    envoy = {
      name                 = "${local.name}-envoy"
      protocol             = "HTTP"
      port                 = 8080
      target_type          = "ip"
      create_attachment    = false # pods are registered by the TargetGroupBinding
      deregistration_delay = 30
      health_check = {
        path                = "/ready"
        port                = "19003"
        matcher             = "200"
        interval            = 10
        timeout             = 5
        healthy_threshold   = 2
        unhealthy_threshold = 2
      }
    }
  }

  listeners = {
    # Anything not matched by a rule is a 404, never a random backend.
    https = {
      port            = 443
      protocol        = "HTTPS"
      ssl_policy      = "ELBSecurityPolicy-TLS13-1-2-2021-06"
      certificate_arn = var.certificate_arn
      fixed_response = {
        content_type = "text/plain"
        message_body = "Not Found"
        status_code  = "404"
      }
      rules = {
        api = {
          priority   = 100
          conditions = [{ host_header = { values = [var.api_hostname] } }]
          actions    = [{ forward = { target_group_key = "envoy" } }]
        }
      }
    }
    http = {
      port     = 80
      protocol = "HTTP"
      redirect = {
        port        = "443"
        protocol    = "HTTPS"
        status_code = "HTTP_301"
      }
    }
  }

  # The log bucket policy must exist before the ALB turns access logs on.
  depends_on = [module.alb_logs_bucket]
}
