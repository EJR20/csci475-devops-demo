#!/bin/sh
set -eu
ns=${1:-default}
show() {
    printf '> kubectl %s\n' "$*"
    kubectl "$@"
    printf '\n'
}
show get nodes
show get pods -A
show get deployments -n "$ns"
show get services -n "$ns"
show get pods -n "$ns" -l app=devops-demo -o wide
pod=$(kubectl -n "$ns" get pods -l app=devops-demo -o jsonpath='{.items[0].metadata.name}')
show describe pod "$pod" -n "$ns"
show logs "$pod" -n "$ns"
show rollout status deployment/devops-demo -n "$ns" --timeout=180s
