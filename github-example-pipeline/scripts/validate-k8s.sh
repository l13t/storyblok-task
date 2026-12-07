#!/usr/bin/env bash
# Builds every kustomization and checks it against the Kubernetes and CRD schemas.
# Flux variables are replaced with sample values first.
set -euo pipefail
cd "$(dirname "$0")/../.."

find k8s -name kustomization.yaml -exec dirname {} \; | sort | while read -r dir; do
  echo "== $dir"
  kustomize build "$dir" |
    sed -E 's/\$\{[A-Z_]*_SG\}/sg-0123456789/; s#\$\{DATA_CIDR_[ABC]\}#10.0.0.0/24#; s/\$\{API_HOSTNAME\}/api.example.com/; s/\$\{[A-Z_]+\}/sample/g' |
    kubeconform -strict -summary -kubernetes-version 1.36.0 -schema-location default \
      -schema-location 'https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json'
done
