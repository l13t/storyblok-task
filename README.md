# CloudNova platform

Target AWS setup for the CloudNova API and worker: EKS in 3 AZs, releases with Flux, canary with Flagger, and the way to get there from today's ECS without downtime.

Start with [`docs/design.md`](docs/design.md) ([PDF](docs/design.pdf)): architecture, the decision record and the answers to the three questions.

## What is where

| Path                                 | What                                                                                                                                                            |
| ------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `terraform/00-bootstrap` … `70-flux` | Small stacks, one state each, applied in number order. Each has a README.                                                                                       |
| `k8s/`                               | Everything that runs in the cluster. Flux applies it; see `k8s/README.md` for what the app must do.                                                             |
| `.github/workflows/`                 | `deploy` (build, scan, sign, release), `rollback`, `terraform` (checks and plan on PRs), `kubernetes`, `security`                                               |
| `docs/`                              | Design, diagram (`architecture.drawio`), stack contract, next steps, ADR-002 on tool versions, AI generation errors found in review (`ai-generation-errors.md`) |
| `.tool-versions`                     | Versions of every command line tool, for laptops (mise or asdf) and CI (mise)                                                                                   |

The application code (`app/api`, `app/worker`) is not part of this repository.

## Checks

The same checks run in CI on every pull request, with the same tool versions.

```sh
# Tools from .tool-versions (or: asdf install)
mise install

# Terraform: fmt, validate, tflint, trivy (also as pre-commit hooks)
tflint --init --config=.tflint.hcl
pre-commit run --all-files

# Kubernetes manifests: kustomize build, schema check, trivy
.github/scripts/validate-k8s.sh
trivy config --severity HIGH,CRITICAL k8s
```

Versions: command line tools in `.tool-versions`; CI installs them with mise, see [ADR-002](docs/adr-002-tool-versions.md). Kubernetes 1.36 (`terraform/50-eks/variables.tf`); `kubectl` in `.tool-versions` and `validate-k8s.sh` follow it, so change all three together. AWS ruleset for tflint in `.tflint.hcl`. All Terraform modules, providers and Helm charts were on their latest releases on 2026-12-06.

## Looking at metrics and logs

Grafana runs in the cluster with no public endpoint. From the VPN:

```sh
kubectl -n monitoring get secret kube-prometheus-stack-grafana -o jsonpath='{.data.admin-password}' | base64 -d
kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80
```

Open http://localhost:3000, dashboard "CloudNova release". Data sources: Prometheus in the cluster (last 24 hours), Amazon Managed Prometheus (long term), Loki (logs).

Nothing here has been applied to a real AWS account. Plans were checked with mocked providers, and the canary was tested in a local kind cluster (a release with 8% errors was rolled back, a good one was promoted).

## AI usage

Used Claude Code Opus as main agent to generate code and Codex Sol model as reviewer.

### What AI did

- Planning: options and trade-offs (ECS native canary first, then EKS + Flux + Flagger). I made the decisions
- Code: Terraform stacks 00–70 and outputs contract first, then parallel subagents per stack. Also the k8s manifests and the GitHub workflows
- Docs: design.md, ADRs, the draw.io diagram and the slides. I edited them against the code

### What I controlled

- Architecture choices, scope, what to leave out
- Review of every change. No commits by AI
- The way of working with tooling

### What AI got wrong

- AI uses outdated versions by default
- AI missed the fact user need to have tool to check logs, metrics, and dashboards: Grafana was disabled
- On provide locking didn't consider to add some common platforms different from `darwin_arm64`
