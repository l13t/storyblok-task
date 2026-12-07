# 40-edge

The public entry point. It is separate from the cluster, so cluster changes do not touch it.

## What is inside

- Public load balancer with HTTPS, and its access logs
- Target group for the Envoy pods and the rule that sends api traffic there

**Reads state of:** `10-network`.

The load balancer is in Terraform so that one listener can move traffic from ECS to EKS step by step.
