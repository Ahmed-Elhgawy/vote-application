# Voting Application with Full CI/CD and IaC

This repository contains a full-stack, distributed voting application designed to demonstrate modern DevOps practices. It includes a microservices architecture with a polyglot tech stack, containerization via Docker, Infrastructure as Code (IaC) using Terraform for AWS EKS, Kubernetes manifests, Helm charts for databases, and a comprehensive Jenkins CI/CD pipeline with security scanning.

## Table of Contents
1. [Architecture Overview](#architecture-overview)
2. [Repository Structure](#repository-structure)
3. [Prerequisites](#prerequisites)
4. [Local Development (Docker Compose)](#local-development-docker-compose)
5. [CI/CD Pipeline (Jenkins)](#cicd-pipeline-jenkins)
6. [Infrastructure Provisioning (Terraform)](#infrastructure-provisioning-terraform)
7. [Kubernetes Deployment](#kubernetes-deployment)
8. [Design Decisions & Trade-offs](#design-decisions--trade-offs)

---

## Architecture Overview

The application is based on a 5-service microservices architecture designed to handle high-throughput voting while asynchronously processing results.

![Architecture Diagram](./architecture.excalidraw.png)

### Components flow:

1.  **Vote App (Python/Flask):** A frontend web application that presents voters with two options. It accepts votes and pushes them into a Redis queue.
2.  **Redis (Queue):** An in-memory data structure store used as a temporary message broker to buffer incoming votes.
3.  **Worker (.NET Core):** A background service that continuously watches the Redis queue, retrieves new votes, and stores them persistently in the PostgreSQL database.
4.  **Postgres (Database):** A relational database that serves as the persistent storage for validated votes.
5.  **Result App (Node.js/Angular):** A frontend web application that queries the PostgreSQL database to display real-time voting results.

---

## Repository Structure

A high-level overview of the important directories:

```bash
.
├── application/             # Source code for application microservices
│   ├── vote/                # Python voting frontend
│   ├── result/              # Node.js results frontend
│   ├── worker/              # .NET background worker
│   └── docker-compose.yaml  # For local development and testing
├── Helm/                    # Helm charts for infrastructure dependencies
│   ├── postgresql/          # Postgres Chart
│   └── redis/               # Redis Chart
├── kubernetes/              # Vanilla Kubernetes manifests for the app services
├── terraform/               # IaC to provision AWS EKS Cluster
└── Jenkinsfile              # The CI/CD pipeline definition
```

---

## Prerequisites

To utilize this repository fully, you need the following tools installed:
- Docker Desktop & Docker Compose (for local running and image building)
- Terraform (v1.0+)
- AWS CLI (configured with appropriate credentials)
- kubectl
- Helm (v3+)

---

## Local Development (Docker Compose)

The easiest way to run the entire stack locally for development or testing is using Docker Compose.

1. Navigate to the application directory:

```Bash
cd application
```

2. Start the services:

```Bash
docker-compose up -d --build
```

Once running, you can access the applications (check the docker-compose.yaml file for specific host port mappings if they differ):
- Vote App: http://localhost:8080
- Result App: http://localhost:8081

To tear down the local environment:

```Bash
docker-compose down
```

---

## CI/CD Pipeline (Jenkins)
The project includes a robust Jenkinsfile that automates the Build, Test, and Deploy lifecycle.

### Pipeline Stages:

1. Build Docker Images: Builds the vote, worker, and result images in parallel.
2. Check Container Security (Trivy): Scans the built images for MEDIUM, HIGH, and CRITICAL vulnerabilities using Trivy and publishes an HTML report.
3. Deploy to Docker Instance (Test): Spins up the environment temporarily using docker-compose for integration testing.
4. Check Application is running: Waits for services to stabilize, then runs a "seeding" container to generate synthetic test votes. Sends Slack notifications regarding test success/failure.
5. Destroy Test Environment: Cleans up the Docker Compose test environment.
6. Upload Image to ECR/Hub: Tags the images with the Jenkins BUILD_NUMBER and pushes them to a Docker registry (currently configured for Docker Hub).
7. Manual Gate: Pauses the pipeline and waits for admin approval via Slack/Jenkins UI before proceeding to production deployment.
8. Update K8s Manifest: Dynamically updates the image tags in kubernetes/deployments.yaml to match the newly built version.
9. Deploy AWS Infrastructure: Runs terraform apply to ensure the EKS cluster exists. It also configures kubectl, installs the NGINX Ingress Controller, and the AWS EBS CSI driver via Helm.
10. Deploy to Kubernetes: Upgrades Redis and Postgres using their local Helm charts and applies the application manifests (kubectl apply -f kubernetes/.).

### Required Jenkins Credentials:

- docker-creds: Username and Password for Docker Hub.
- aws-creds: AWS Access Key and Secret Key for Terraform provisioning.
- Slack integration configured for notifications.

---

## Infrastructure Provisioning (Terraform)
The terraform/ directory contains code to provision a managed Kubernetes Cluster (EKS) on AWS within the us-east-1 region.

### To provision manually:

1. Ensure AWS CLI is configured with credentials that have permissions to create EKS, VPC, and IAM resources.
2. Navigate to the directory:

```Bash
cd terraform
```

3. Initialize and apply:

```Bash
terraform init
terraform plan
terraform apply
```

Note: The Jenkins pipeline handles this step automatically.

---

## Kubernetes Deployment
The application uses a hybrid deployment strategy in Kubernetes:

- Stateful infrastructure (Redis, Postgres) are deployed using Helm charts located in the Helm/ directory to manage storage and complexity.
- Application services (Vote, Result, Worker) are deployed using standard Kubernetes manifests located in the kubernetes/ directory.

Manual Deployment Steps (assuming EKS is running):

1. Connect to your cluster:

```Bash
aws eks update-kubeconfig --region us-east-1 --name eks-cluster
```
2. Create the namespace:

```Bash
kubectl create namespace vote
```
3. Install chart dependencies:

```Bash
helm dependency update ./Helm/postgresql
helm dependency update ./Helm/redis
```
4. Deploy databases via Helm:

```Bash
helm install db ./Helm/postgresql -n vote
helm install redis ./Helm/redis -n vote
```
5. Deploy application manifests:

```Bash
kubectl apply -n vote -f kubernetes/
```

---

## Design Decisions & Trade-offs

1. Microservices vs. Monolith
- Decision: Adopted a microservices architecture splitting frontend collection, processing, storage, and result viewing.
- Benefit: Allows independent scaling. For example, during an election, the vote app and redis queue can be scaled significantly higher than the result app. It also enables a polyglot technology stack suited for each task.
- Trade-off: Increases operational complexity in deployment, networking, and monitoring compared to a monolithic application.

2. Polyglot Tech Stack
- Decision: Used Python for simple frontend inputs, .NET for robust background processing, and Node.js for reactive result display.
- Benefit: Demonstrates how different languages and frameworks can interoperate in a containerized environment.
- Trade-off: Requires a broader skill set to maintain the entire codebase and complicates the build process (as seen in the Jenkinsfile building three distinct images).

3. Asynchronous Processing (CQRS-lite)
- Decision: Decoupled the vote "write" action from the vote "store" action using Redis as a buffer.
- Benefit: High Availability and responsiveness. The voting frontend doesn't need to wait for the database lock. If the DB is slow, Redis buffers the traffic, preventing data loss during spikes.
- Trade-off: Eventual consistency. The "Result" view might lag slightly behind real-time by a few seconds depending on the worker's processing speed.

4. Hybrid K8s Deployment (Helm + Manifests)
- Decision: Used Helm for complex, stateful services (Postgres, Redis) and vanilla manifests for the stateless application code.
- Benefit: Helm manages the complexity of setting up persistent volumes, replication, and upgrades for databases easily. Vanilla manifests are simpler and more transparent for frequently changing application code.
- Trade-off: Managing two different deployment methodologies requires knowledge of both tools.

5. Jenkins for CI/CD
- Decision: Utilized a scripted Jenkinsfile pipeline.
- Benefit: Extremely flexible, allowing for complex workflows like integration testing via docker-compose within the pipeline, manual approval gates, and infrastructure provisioning steps interspersed with deployment steps.
- Trade-off: Requires maintaining a Jenkins server infrastructure versus using a SaaS product like GitHub Actions.