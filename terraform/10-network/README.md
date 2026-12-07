# 10-network

The network that all other stacks run in.

## What is inside

- VPC across 3 availability zones, with public, app and data subnets
- One NAT gateway per zone
- Data subnets have no route to the internet; a network ACL limits who can reach them
- VPC endpoints, so AWS API traffic stays off the internet
- VPC flow logs, encrypted

**Reads state of:** none.
