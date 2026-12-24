
pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
        timeout(time: 45, unit: 'MINUTES')
    }

    tools {
        terraform 'terraform'
        ansible 'ansible'
    }

    environment {
        AWS_ACCESS_KEY_ID     = credentials('AWS_KEY')
        AWS_SECRET_ACCESS_KEY = credentials('AWS_SECRET')
        AWS_DEFAULT_REGION    = 'us-east-1'

        GIT_REPO = 'https://github.com/NEMCO-Templates/spring-petclinic.git'

        SSH_KEY = '/var/lib/jenkins/.ssh/mujahed.pem'
        VM_USER = 'ubuntu'

        PATH = "/usr/local/bin:/usr/bin:/bin:${env.HOME}/.local/bin:${env.PATH}"
    }

    stages {

        stage('Git Clone') {
            steps {
                git branch: 'main', url: "${env.GIT_REPO}"

                sh '''
                    set -e

                    test -f main.tf
                    test -f variables.tf
                    test -f outputs.tf
                    test -f setup.yml

                    echo "Repository files verified."
                '''
            }
        }

        stage('Terraform Init and Validate') {
            steps {
                sh '''
                    set -e

                    terraform init
                    terraform validate
                '''
            }
        }

        stage('Terraform Plan and Apply') {
            steps {
                sh '''
                    set -e

                    terraform plan -out=tfplan
                    terraform apply -auto-approve tfplan
                '''
            }
        }

        stage('Get AWS EC2 Public IP') {
            steps {
                script {
                    env.EC2_IP = sh(
                        script: 'terraform output -raw tomcat_server_ip',
                        returnStdout: true
                    ).trim()

                    if (!env.EC2_IP) {
                        error('Terraform output tomcat_server_ip is empty.')
                    }

                    env.APP_URL = "http://${env.EC2_IP}:8080"

                    echo "AWS EC2 Public IP: ${env.EC2_IP}"
                    echo "Application URL: ${env.APP_URL}"
                }
            }
        }

        stage('Wait for Ubuntu SSH') {
            steps {
                sh '''
                    set -e

                    test -f "$SSH_KEY"
                    chmod 600 "$SSH_KEY"

                    echo "Waiting for SSH on ${VM_USER}@${EC2_IP}..."

                    for i in $(seq 1 30); do

                        if ssh -i "$SSH_KEY" \
                            -o BatchMode=yes \
                            -o StrictHostKeyChecking=no \
                            -o ConnectTimeout=5 \
                            "${VM_USER}@${EC2_IP}" \
                            "echo SSH_READY"; then

                            echo "SSH connection established."

                            ssh -i "$SSH_KEY" \
                                -o BatchMode=yes \
                                -o StrictHostKeyChecking=no \
                                "${VM_USER}@${EC2_IP}" \
                                "cloud-init status --wait || true"

                            exit 0
                        fi

                        echo "SSH not ready. Attempt $i/30..."
                        sleep 10
                    done

                    echo "Timed out waiting for SSH."
                    exit 1
                '''
            }
        }

        stage('Ansible Ping') {
            steps {
                sh '''
                    set -e

                    ansible all \
                        -i "${EC2_IP}," \
                        -u "$VM_USER" \
                        --private-key "$SSH_KEY" \
                        --ssh-common-args='-o StrictHostKeyChecking=no' \
                        -m ping
                '''
            }
        }

        stage('Run Ansible Setup') {
            steps {
                sh '''
                    set -e

                    ansible-playbook \
                        -i "${EC2_IP}," \
                        -u "$VM_USER" \
                        --private-key "$SSH_KEY" \
                        --ssh-common-args='-o StrictHostKeyChecking=no' \
                        setup.yml
                '''
            }
        }

        stage('Verify Spring PetClinic') {
            steps {
                sh '''
                    set -e

                    echo "Checking ${APP_URL}..."

                    for i in $(seq 1 20); do

                        if curl -fsS "$APP_URL" > /dev/null; then
                            echo "Spring PetClinic is UP!"
                            echo "Application URL: ${APP_URL}"
                            exit 0
                        fi

                        echo "Waiting for application ($i/20)..."
                        sleep 5
                    done

                    echo "Spring PetClinic did not respond."
                    exit 1
                '''
            }
        }
    }

    post {

        always {
            sh 'rm -f tfplan'
        }

        success {
            echo "Deployment successful!"
            echo "Spring PetClinic URL: ${env.APP_URL}"
        }

        failure {
            echo "Pipeline failed."
            echo "Check Jenkins Console Output."
            echo "Check EC2 logs: sudo journalctl -u spring-petclinic -n 100"
        }
    }
}
