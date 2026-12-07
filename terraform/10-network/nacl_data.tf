# NACL rules for the data subnets (second layer behind security groups).
# NACLs are stateless, so return traffic needs explicit ephemeral rules.
# Anything not allowed here hits the implicit deny.

locals {
  data_inbound_acl_rules = concat(
    # Every (app CIDR, port) pair gets its own rule.
    flatten([
      for i, cidr in local.app_subnet_cidrs : [
        for j, port in [5432, 6379] : {
          rule_number = 100 + i * 10 + j, rule_action = "allow", protocol = "tcp"
          cidr_block  = cidr, from_port = port, to_port = port
        }
      ]
    ]),
    # Redis primary and replica live in different data subnets and replicate over
    # 6379. Without these rules Multi-AZ replication and failover would break.
    [for i, cidr in local.data_subnet_cidrs : {
      rule_number = 200 + i * 10, rule_action = "allow", protocol = "tcp"
      cidr_block  = cidr, from_port = 6379, to_port = 6379
    }],
    [for i, cidr in local.data_subnet_cidrs : {
      rule_number = 300 + i * 10, rule_action = "allow", protocol = "tcp"
      cidr_block  = cidr, from_port = 1024, to_port = 65535
    }],
  )

  data_outbound_acl_rules = concat(
    [for i, cidr in local.app_subnet_cidrs : {
      rule_number = 100 + i * 10, rule_action = "allow", protocol = "tcp"
      cidr_block  = cidr, from_port = 1024, to_port = 65535
    }],
    [for i, cidr in local.data_subnet_cidrs : {
      rule_number = 200 + i * 10, rule_action = "allow", protocol = "tcp"
      cidr_block  = cidr, from_port = 6379, to_port = 6379
    }],
    [for i, cidr in local.data_subnet_cidrs : {
      rule_number = 300 + i * 10, rule_action = "allow", protocol = "tcp"
      cidr_block  = cidr, from_port = 1024, to_port = 65535
    }],
  )
}
