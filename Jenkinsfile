pipeline {
    agent any

    environment {
        DOCKER_CRED = credentials('docker-creds')
        DOCKER_REPO = "elhgawy/"
    }

    stages {
        stage('Build Docker Images') {
            steps {
                script {
                    sh 'docker build -t api ./application/vote/'
                    sh 'docker build -t worker ./application/worker/'
                    sh 'docker build -t frontend ./application/result/'
                }
            }
        }

        stage('Check Container Security') {
            steps {
                script {
                    sh 'trivy image --severity MEDIUM,HIGH,CRITICAL --format template --template "@/usr/bin/html.tpl" -o trivy-api.html vote'
                    sh 'trivy image --severity MEDIUM,HIGH,CRITICAL --format template --template "@/usr/bin/html.tpl" -o trivy-worker.html worker'
                    sh 'trivy image --severity MEDIUM,HIGH,CRITICAL --format template --template "@/usr/bin/html.tpl" -o trivy-frontend.html result'
                }
            }
            post {
                success {
                    publishHTML([
                        reportDir: '.',
                        reportFiles: 'trivy-api.html,trivy-worker.html,trivy-frontend.html',
                        reportName: 'Trivy Vulnerability Report',
                        keepAll: true,
                        alwaysLinkToLastBuild: true,
                        allowMissing: false
                    ])
                }
            }
        }

        stage('Deploy to Docker Instance') {
            steps {
                script {
                    sh """
                        docker-compose -f application/docker-compose.yaml up -d --build
                    """
                }
            }
        }

        stage('Check the Application is running') {
            steps {
                script {
                    sleep 30
                    sh """
                        docker compose run --rm seed
                    """
                }
            }
            post {
                success {
                    slackSend color: "good", message: "✅ The Test successed"
                }
                failure {
                    slackSend color: "danger", message: "❌ The Test Failed"
                }
            }
        }

        stage('Destroy Test enviornment') {
            steps {
                script {
                    sh """
                        docker-compose -f application/docker-compose.yaml down
                    """
                }
            }
        }

        stage('Upload Image to ECR repos') {
            steps {
                script {
                    sh """
                        echo $DOCKER_CRED_PSW | docker login -u $DOCKER_CRED_USR --password-stdin
                        docker tag application-vote ${DOCKER_REPO}/vote:${env.BUILD_NUMBER}
                        docker tag application-worker ${DOCKER_REPO}/worker:${env.BUILD_NUMBER}
                        docker tag application-result ${DOCKER_REPO}/result:${env.BUILD_NUMBER}
                        docker push ${DOCKER_REPO}/vote:${env.BUILD_NUMBER}
                        docker push ${DOCKER_REPO}/worker:${env.BUILD_NUMBER}
                        docker push ${DOCKER_REPO}/result:${env.BUILD_NUMBER}
                    """
                }
            }
        }

        stage('Manual Gate') {
            steps {
                slackSend color: 'good', message: "Waiting for Admin Response..."
                script {
                    def userInput = input(
                        id: 'UserInput',
                        message: "Choose the next action:",
                        parameters: [
                            choice(name: 'ACTION', choices: ['Continue', 'Abort'], description: 'Select what to do')
                        ]
                    )
                    echo "You chose: ${userInput}"
                    if (userInput == 'Abort') {
                        currentBuild.result = 'ABORTED'
                        error("Pipeline aborted by user")
                    }
                }
            }
        }

        stage('Update K8s Manifest') {
            steps {
                script {
                    sh """
                       sed -i 's|${DOCKER_REPO}/vote:[^[:space:]]*|${DOCKER_REPO}/vote:${env.BUILD_NUMBER}|' kubernetes/deployments.yaml
                       sed -i 's|${DOCKER_REPO}/worker:[^[:space:]]*|${DOCKER_REPO}/worker:${env.BUILD_NUMBER}|' kubernetes/deployments.yaml
                       sed -i 's|${DOCKER_REPO}/result:[^[:space:]]*|${DOCKER_REPO}/result:${env.BUILD_NUMBER}|' kubernetes/deployments.yaml
                    """
                }
            }
        }

        stage("deply AWS Infrastructure using terraform") {
            steps {
                script {
                    withAWS(credentials: 'aws-creds') {
                        sh """
                            cd infrastructure/terraform/
                            terraform init
                            terraform apply -auto-approve
                            aws eks update-kubeconfig --region us-east-1 --name eks-cluster
                            # Install NGINX Ingress Controller
                            helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
                            helm repo update
                            kubectl create namespace ingress-nginx
                            helm install nginx-ingress ingress-nginx/ingress-nginx \
                                --namespace ingress-nginx \
                                --set controller.replicaCount=2 \
                                --set controller.nodeSelector."kubernetes\.io/os"=linux \
                                --set defaultBackend.nodeSelector."kubernetes\.io/os"=linux
                            # Install AWS EBS CSI Driver
                            curl -o ebs-csi-policy.json https://raw.githubusercontent.com/kubernetes-sigs/aws-ebs-csi-driver/master/docs/example-iam-policy.json
                            aws iam create-policy \
                                --policy-name AmazonEKS_EBS_CSI_Driver_Policy \
                                --policy-document file://ebs-csi-policy.json
                            eksctl create iamserviceaccount \
                                --cluster eks-cluster \
                                --namespace kube-system \
                                --name ebs-csi-controller-sa \
                                --approve
                            helm repo add aws-ebs-csi-driver https://kubernetes-sigs.github.io/aws-ebs-csi-driver
                            helm repo update
                            helm install aws-ebs-csi-driver aws-ebs-csi-driver/aws-ebs-csi-driver \
                                --namespace kube-system \
                                --set serviceAccount.controller.create=false \
                                --set serviceAccount.controller.name=ebs-csi-controller-sa
                        """
                    }
                }
            }
        }

        stage('deploy the application on kubernetes cluster') {
            steps {
                script {
                        sh """
                            kubectl apply -f kubernetes/namespace.yaml
                            helm upgrade db ./Helm/postgresql -n vote
                            helm upgrade redis ./Helm/redis -n vote
                            kubectl apply -n vote -f kubernetes/.
                        """
                }
            }
        }
    
    }
    post {
        success {
            slackSend color: 'good', message: "✅ SUCCESS: ${env.JOB_NAME} #${env.BUILD_NUMBER} (<${env.BUILD_URL}|Open>)"
        }
        failure {
            slackSend color: 'danger', message: "❌ FAILURE: ${env.JOB_NAME} #${env.BUILD_NUMBER} (<${env.BUILD_URL}|Open>)"
        }
        unstable {
            slackSend color: 'warning', message: "⚠️ UNSTABLE: ${env.JOB_NAME} #${env.BUILD_NUMBER} (<${env.BUILD_URL}|Open>)"
        }
    }
}