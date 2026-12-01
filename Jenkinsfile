pipeline {
 agent any
 tools { maven 'Maven' }
 options { skipDefaultCheckout(); disableConcurrentBuilds(); timestamps() }
 parameters {
  string(name: 'DOCKERHUB_USER', defaultValue: '', description: 'Docker Hub account name; public repository devops-demo')
  string(name: 'KUBE_NAMESPACE', defaultValue: 'csci475', description: 'Approved existing namespace')
 }
 stages {
  stage('Checkout') { steps { deleteDir(); checkout scm; script { if (isUnix()) { sh 'git branch -a; git log -1 --oneline; git rev-parse HEAD' } else { bat 'git branch -a && git log -1 --oneline && git rev-parse HEAD' } } } }
  stage('Maven build and test') {
   steps {
    script {
     if (isUnix()) {
      sh 'java -version && mvn -version && mvn -B clean verify'
     } else {
      bat 'java -version && call mvn -version && call mvn -B clean verify'
     }
    }
   }
   post { always { junit allowEmptyResults: false, testResults: 'target/surefire-reports/*.xml' } }
  }
  stage('Docker build') { steps { script { if (!(params.DOCKERHUB_USER ==~ /[a-z0-9][a-z0-9_-]*/)) { error('Set a valid Docker Hub username') }; env.IMAGE = "docker.io/${params.DOCKERHUB_USER}/devops-demo:${env.BUILD_NUMBER}" }; script { if (isUnix()) { sh 'docker build -t "$IMAGE" .' } else { bat 'docker build -t "%IMAGE%" .' } } } }
  stage('Docker Hub push') { steps { withCredentials([usernamePassword(credentialsId: 'dockerhub', usernameVariable: 'DH_USER', passwordVariable: 'DH_TOKEN')]) { script { if (isUnix()) { sh '''set +x
set -eu
export DOCKER_CONFIG=$(mktemp -d)
trap 'rm -rf "$DOCKER_CONFIG"' EXIT
[ "$DH_USER" = "$DOCKERHUB_USER" ] || { echo 'Docker Hub username mismatch' >&2; exit 1; }
printf '%s\\n' '{"auths":{"https://index.docker.io/v1/":{}}}' > "$DOCKER_CONFIG/config.json"
printf '%s' "$DH_TOKEN" | docker login -u "$DH_USER" --password-stdin
docker push "$IMAGE"
''' } else { powershell '.\\scripts\\windows.ps1 -Stage Push' } } } } }
  stage('Kubernetes access') { steps { withCredentials([file(credentialsId: 'kubeconfig', variable: 'KUBECONFIG')]) { script { if (isUnix()) { sh 'kubectl version --client; kubectl -n "$KUBE_NAMESPACE" get deployments' } else { powershell '.\\scripts\\windows.ps1 -Stage Access' } } } } }
  stage('Deploy') { steps { withCredentials([file(credentialsId: 'kubeconfig', variable: 'KUBECONFIG')]) { script { if (isUnix()) { sh '''set -eu
mkdir -p evidence
sed "s|"'${IMAGE}'"|$IMAGE|g" k8s/deployment.yaml > evidence/deployment-applied.yaml
kubectl -n "$KUBE_NAMESPACE" apply -f evidence/deployment-applied.yaml -f k8s/service.yaml
''' } else { powershell '.\\scripts\\windows.ps1 -Stage Deploy' } } } } }
  stage('Verify and collect evidence') { steps { withCredentials([file(credentialsId: 'kubeconfig', variable: 'KUBECONFIG')]) { script { if (isUnix()) { sh '''set -eu
kubectl -n "$KUBE_NAMESPACE" rollout status deployment/devops-demo --timeout=180s
kubectl -n "$KUBE_NAMESPACE" wait --for=condition=Ready pod -l app=devops-demo --timeout=180s
deployed=$(kubectl -n "$KUBE_NAMESPACE" get deployment devops-demo -o 'jsonpath={.spec.template.spec.containers[0].image}')
[ "$deployed" = "$IMAGE" ] || { echo "Unexpected deployed image: $deployed" >&2; exit 1; }
printf 'Published and deployed image: %s\\n' "$deployed"
kubectl -n "$KUBE_NAMESPACE" port-forward service/devops-demo 18080:80 > evidence/port-forward.log 2>&1 &
pid=$!
trap 'kill "$pid" 2>/dev/null || true' EXIT
curl --retry 15 --retry-connrefused --retry-delay 1 -fsS http://127.0.0.1:18080/ > evidence/application.html
grep -q 'Application is running' evidence/application.html
sh scripts/evidence.sh "$KUBE_NAMESPACE" > evidence/kubernetes.txt 2>&1
cat evidence/kubernetes.txt
''' } else { powershell '.\\scripts\\windows.ps1 -Stage Verify' } } } } }
 }
 post { always { archiveArtifacts artifacts: 'evidence/*', allowEmptyArchive: true } }
}
