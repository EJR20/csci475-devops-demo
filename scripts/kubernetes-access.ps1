$ErrorActionPreference = 'Stop'
$namespace = 'csci475'
$account = 'jenkins-devops'
$kubectl = Join-Path $env:ProgramFiles 'Docker\Docker\resources\bin\kubectl.exe'

function Invoke-Kubectl {
    & $kubectl @args
    if ($LASTEXITCODE -ne 0) {
        throw "kubectl failed with exit code $LASTEXITCODE."
    }
}

$context = Invoke-Kubectl config current-context
$cluster = Invoke-Kubectl --context $context config view --minify --flatten -o 'jsonpath={.clusters[0].cluster}' | ConvertFrom-Json
if ($context -ne 'docker-desktop' -or $cluster.server -notmatch '^https://(kubernetes\.docker\.internal|localhost|127\.0\.0\.1):6443/?$') {
    throw 'Select the local Docker Desktop Kubernetes context before running this script.'
}
if (!$cluster.'certificate-authority-data' -or $cluster.'insecure-skip-tls-verify') {
    throw 'The local Kubernetes context must include a trusted certificate authority.'
}

Invoke-Kubectl --context $context --request-timeout=10s get nodes
@'
apiVersion: v1
kind: Namespace
metadata:
  name: csci475
---
apiVersion: v1
kind: ServiceAccount
metadata:
  name: jenkins-devops
  namespace: csci475
---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: jenkins-devops
  namespace: csci475
rules:
  - apiGroups: [apps]
    resources: [deployments]
    verbs: [get, list, watch, create, patch]
  - apiGroups: [""]
    resources: [services]
    verbs: [get, list, watch, create, patch]
  - apiGroups: [""]
    resources: [pods, events]
    verbs: [get, list, watch]
  - apiGroups: [""]
    resources: [pods/log]
    verbs: [get]
  - apiGroups: [""]
    resources: [pods/portforward]
    verbs: [get, create]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: jenkins-devops
  namespace: csci475
subjects:
  - kind: ServiceAccount
    name: jenkins-devops
    namespace: csci475
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: Role
  name: jenkins-devops
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: csci475-jenkins-evidence
rules:
  - apiGroups: [""]
    resources: [nodes, pods]
    verbs: [list]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: csci475-jenkins-evidence
subjects:
  - kind: ServiceAccount
    name: jenkins-devops
    namespace: csci475
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: csci475-jenkins-evidence
'@ | Invoke-Kubectl --context $context apply -f -

$token = Invoke-Kubectl --context $context -n $namespace create token $account --duration=8h
if (!$token) { throw 'Kubernetes did not return a service account token.' }

$profile = Join-Path $env:LOCALAPPDATA 'CSCI475'
New-Item -ItemType Directory -Force -Path $profile | Out-Null
$credentialPath = Join-Path $profile 'jenkins-kubeconfig'
$config = @{
    apiVersion = 'v1'
    kind = 'Config'
    clusters = @(@{ name = $context; cluster = @{
        server = $cluster.server
        'certificate-authority-data' = $cluster.'certificate-authority-data'
    } })
    users = @(@{ name = $account; user = @{ token = $token } })
    contexts = @(@{ name = $account; context = @{ cluster = $context; user = $account; namespace = $namespace } })
    'current-context' = $account
} | ConvertTo-Json -Depth 8
[IO.File]::WriteAllText($credentialPath, $config)

Invoke-Kubectl --kubeconfig $credentialPath --request-timeout=10s get nodes
Invoke-Kubectl --kubeconfig $credentialPath --request-timeout=10s get deployments -n $namespace
Write-Output "Jenkins secret file path: $credentialPath"
