pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
        timeout(time: 45, unit: 'MINUTES')
    }

    environment {
        AWS_ACCESS_KEY_ID     = credentials('AWS_KEY')
        AWS_SECRET_ACCESS_KEY = credentials('AWS_SECRET')
        AWS_DEFAULT_REGION    = 'us-east-1'
        GIT_REPO              = 'https://github.com/NEMCO-Templates/spring-petclinic.git'
        PATH                  = "/usr/local/bin:/usr/bin:/bin:${env.HOME}/.local/bin:${env.PATH}"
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
                    echo "AWS EC2 Public IP : ${env.EC2_IP}"
                    echo "Application URL   : ${env.APP_URL}"
                }
            }
        }

        stage('Wait for Ubuntu SSH') {
            steps {
                withCredentials([
                    sshUserPrivateKey(
                        credentialsId: 'AWS_VM_SSH_KEY',
                        keyFileVariable: 'SSH_KEY',
                        usernameVariable: 'VM_USER'
                    )
                ]) {
                    sh '''
                        set -e
                        chmod 600 "$SSH_KEY"
                        echo "Waiting for SSH on ${VM_USER}@${EC2_IP}..."

                        for i in $(seq 1 30); do
                            if ssh -i "$SSH_KEY" \
                                -o BatchMode=yes \
                                -o StrictHostKeyChecking=no \
                                -o ConnectTimeout=5 \
                                "${VM_USER}@${EC2_IP}" \
                                "echo SSH_READY"; then
                                echo "SSH connection established. Waiting for cloud-init to finish..."
                                ssh -i "$SSH_KEY" \
                                    -o BatchMode=yes \
                                    -o StrictHostKeyChecking=no \
                                    "${VM_USER}@${EC2_IP}" \
                                    "cloud-init status --wait || true"
                                exit 0
                            fi
                            echo "SSH not ready yet. Attempt $i/30..."
                            sleep 10
                        done

                        echo "Timed out waiting for SSH on ${EC2_IP}"
                        exit 1
                    '''
                }
            }
        }

        stage('Ansible Ping') {
            steps {
                withCredentials([
                    sshUserPrivateKey(
                        credentialsId: 'AWS_VM_SSH_KEY',
                        keyFileVariable: 'SSH_KEY',
                        usernameVariable: 'VM_USER'
                    )
                ]) {
                    sh '''
                        set -e
                        chmod 600 "$SSH_KEY"
                        ansible all \
                          -i "${EC2_IP}," \
                          -u "$VM_USER" \
                          --private-key "$SSH_KEY" \
                          --ssh-common-args='-o StrictHostKeyChecking=no' \
                          -m ping
                    '''
                }
            }
        }

        stage('Run Ansible setup.yml') {
            steps {
                withCredentials([
                    sshUserPrivateKey(
                        credentialsId: 'AWS_VM_SSH_KEY',
                        keyFileVariable: 'SSH_KEY',
                        usernameVariable: 'VM_USER'
                    )
                ]) {
                    sh '''
                        set -e
                        chmod 600 "$SSH_KEY"
                        ansible-playbook \
                          -i "${EC2_IP}," \
                          -u "$VM_USER" \
                          --private-key "$SSH_KEY" \
                          --ssh-common-args='-o StrictHostKeyChecking=no' \
                          setup.yml
                    '''
                }
            }
        }

        stage('Verify Spring PetClinic') {
            steps {
                sh '''
                    set -e
                    echo "Checking ${APP_URL}..."

                    for i in $(seq 1 20); do
                        if curl -fsS "$APP_URL" > /dev/null; then
                            echo "Spring PetClinic is UP at ${APP_URL}"
                            exit 0
                        fi
                        echo "Waiting for application ($i/20)..."
                        sleep 5
                    done

                    echo "Spring PetClinic did not respond at ${APP_URL}"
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
            echo "Deployment complete! Access Spring PetClinic at ${env.APP_URL}"
        }
        failure {
            echo "Pipeline failed. Check Jenkins Console Output and EC2 logs (journalctl -u spring-petclinic)."
        }
    }
}
