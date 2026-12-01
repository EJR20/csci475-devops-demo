param([Parameter(Mandatory=$true)][ValidateSet('Push','Access','Deploy','Verify')][string]$Stage)
$ErrorActionPreference = 'Stop'
function Run-Kube {
  & kubectl @args
  if ($LASTEXITCODE -ne 0) { throw "kubectl $($args -join ' ') failed ($LASTEXITCODE)" }
}
function Write-KubeEvidence {
  Write-Output "> kubectl $($args -join ' ')"
  Run-Kube @args
  Write-Output ''
}
$ns = $env:KUBE_NAMESPACE
switch ($Stage) {
 Push {
  if ($env:DH_USER -cne $env:DOCKERHUB_USER) { throw 'Docker Hub username mismatch' }
  $env:DOCKER_CONFIG = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
  New-Item -ItemType Directory $env:DOCKER_CONFIG | Out-Null
  try {
   # Keep the login out of the Windows credential store and other Docker configurations.
   '{"auths":{"https://index.docker.io/v1/":{}}}' | Set-Content -Encoding ascii (Join-Path $env:DOCKER_CONFIG 'config.json')
   $docker = (Get-Command docker.exe -CommandType Application).Source
   $token = ([string]$env:DH_TOKEN).Trim()
   if ($token -notmatch '^dckr_pat_[A-Za-z0-9_-]+$') {
    throw 'Enter a Docker Hub personal access token in the dockerhub credential password field.'
   }
   $login = New-Object Diagnostics.ProcessStartInfo
   $login.FileName = $docker
   $login.Arguments = '--config "{0}" login --username {1} --password-stdin' -f $env:DOCKER_CONFIG, $env:DH_USER
   $login.UseShellExecute = $false
   $login.CreateNoWindow = $true
   $login.RedirectStandardInput = $true
   $bytes = [Text.Encoding]::UTF8.GetBytes($token)
   $token = $null
   $loginProcess = $null
   try {
    $loginProcess = [Diagnostics.Process]::Start($login)
    $stdin = $loginProcess.StandardInput.BaseStream
    $stdin.Write($bytes, 0, $bytes.Length)
    $stdin.Close()
    $loginProcess.WaitForExit()
    if ($loginProcess.ExitCode -ne 0) { throw 'Docker Hub rejected the token stored in Jenkins.' }
   } finally {
    [Array]::Clear($bytes, 0, $bytes.Length)
    if ($loginProcess) { $loginProcess.Dispose() }
   }
   & $docker --config $env:DOCKER_CONFIG push $env:IMAGE
   if ($LASTEXITCODE -ne 0) { throw 'Docker push failed' }
  } finally {
   $config = Join-Path $env:DOCKER_CONFIG 'config.json'
   if (Test-Path -LiteralPath $config) { Remove-Item -LiteralPath $config -Force }
   Remove-Item -LiteralPath $env:DOCKER_CONFIG -Force
  }
 }
 Access { Run-Kube version --client; Run-Kube -n $ns get deployments }
 Deploy {
  New-Item -ItemType Directory -Force evidence | Out-Null
  (Get-Content k8s/deployment.yaml -Raw).Replace('${IMAGE}', $env:IMAGE) | Set-Content -Encoding ascii evidence/deployment-applied.yaml
  Run-Kube -n $ns apply -f evidence/deployment-applied.yaml -f k8s/service.yaml
 }
 Verify {
  Run-Kube -n $ns rollout status deployment/devops-demo --timeout=180s
  Run-Kube -n $ns wait --for=condition=Ready pod -l app=devops-demo --timeout=180s
  $deployedImage = Run-Kube -n $ns get deployment devops-demo -o 'jsonpath={.spec.template.spec.containers[0].image}'
  if ($deployedImage -cne $env:IMAGE) { throw "Unexpected deployed image: $deployedImage" }
  Write-Output "Published and deployed image: $deployedImage"
  $p = Start-Process kubectl -ArgumentList @('-n',$ns,'port-forward','service/devops-demo','18080:80') -PassThru -NoNewWindow -RedirectStandardOutput evidence/port-forward.log -RedirectStandardError evidence/port-forward-error.log
  try {
   $response = $null
   for ($i=0; $i -lt 30; $i++) { if ($p.HasExited) { throw 'Port forwarding exited' }; try { $response = Invoke-WebRequest -UseBasicParsing http://127.0.0.1:18080/ -TimeoutSec 3; break } catch { Start-Sleep -Seconds 1 } }
   if (!$response -or $response.Content -notmatch 'Application is running') { throw 'HTTP verification failed' }
   [IO.File]::WriteAllText((Join-Path (Get-Location) 'evidence/application.html'), $response.Content)
   Write-Output "HTTP $($response.StatusCode) from Kubernetes Service devops-demo"
  } finally { if (!$p.HasExited) { Stop-Process -Id $p.Id } }
  & {
   Write-Output "Verified Deployment image: $deployedImage"
   Write-KubeEvidence get nodes
   Write-KubeEvidence get pods -A
   Write-KubeEvidence get deployments -n $ns
   Write-KubeEvidence get services -n $ns
   Write-KubeEvidence get pods -n $ns -l app=devops-demo -o wide
   $pod = Run-Kube -n $ns get pods -l app=devops-demo -o 'jsonpath={.items[0].metadata.name}'
   Write-KubeEvidence describe pod $pod -n $ns
   Write-KubeEvidence logs $pod -n $ns
   Write-KubeEvidence rollout status deployment/devops-demo -n $ns --timeout=180s
  } | Tee-Object -FilePath evidence/kubernetes.txt
 }
}
