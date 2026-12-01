# CSCI 475 DevOps Demo
A Java 17 HTTP web application with a home page and `/health` endpoint. Build and test with `mvn -B clean verify`. Start the executable JAR with `java -Dport=18082 -jar target/devops-demo-1.0.0.jar` and open http://localhost:18082. This local port avoids Jenkins' usual port 8080.

## Project files
- `pom.xml`: Maven compilation, JUnit tests and executable JAR packaging.
- `src/`: application and automated tests.
- `Dockerfile`, `.dockerignore`: container packaging of the Maven-built JAR.
- `Jenkinsfile`: checkout, Maven, Docker build/push, Kubernetes access/deployment and verification.
- `k8s/`: Deployment template (Jenkins replaces the literal image placeholder) and ClusterIP Service.
- `scripts/windows.ps1`, `scripts/evidence.sh`: Windows deployment and verification, and Unix Kubernetes operations evidence.

## Configure and run
1. Push this directory to a GitHub repository on main. Use a public repository or configure Git credentials in Jenkins.
2. Create a public Docker Hub repository named `devops-demo`. Create a scoped read/write access token.
3. Use an approved Windows or Linux Jenkins agent with Java 17 or later, Maven, Git, Docker CLI with daemon access, kubectl and curl (Linux) or PowerShell (Windows). In Manage Jenkins → Tools, select the existing Maven installation named `Maven`. Use Jenkins Pipeline, Git, Credentials Binding, JUnit and Timestamper. Pipeline Graph View displays stage results. Docker and Kubernetes operations use their CLIs.
4. Add Jenkins username/password credential `dockerhub` (username and token) and secret-file credential `kubeconfig` (approved kubeconfig with reachable cluster endpoint and usable authentication). Never commit credentials. The identity needs namespace deployment/service/pod permissions and cluster-wide read access for nodes and all-namespace Pods, subject to administrator approval.
5. Create Pipeline job, select Pipeline script from SCM, Git, repository URL, branch `*/main`, script path `Jenkinsfile`. Run once to load parameters if necessary, then Build with Parameters using Docker Hub username and approved namespace. Verify all stages succeed.
6. Download the Jenkins build's evidence and record the successful stage view and Docker Hub tag. On a machine with cluster access, run `kubectl -n csci475 port-forward service/devops-demo 18081:80` using the same namespace as the build. Open http://localhost:18081 for the browser screenshot. Confirm that the registry tag matches the image logged by the verification stage.
7. Update report with actual results and troubleshooting, and ZIP source, evidence and report. Do not submit this draft as proof of successful deployment.
