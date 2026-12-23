#!/bin/bash
sudo apt-get update
sudo apt-get install -y ca-certificates curl git
curl -fsSL https://get.docker.com -o /tmp/get-docker.sh
sudo sh /tmp/get-docker.sh
sudo usermod -aG docker ubuntu
curl -fsSLo /tmp/kubectl \
  "https://dl.k8s.io/release/v1.30.1/bin/linux/amd64/kubectl"
sudo install -m 0755 /tmp/kubectl /usr/local/bin/kubectl
kubectl version --client
curl -fsSLo /tmp/minikube \
  "https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64"
sudo install -m 0755 /tmp/minikube /usr/local/bin/minikube
rm -f /tmp/get-docker.sh /tmp/kubectl /tmp/minikube
sudo -u ubuntu -H minikube start --driver=docker --force-systemd \
  --listen-address=0.0.0.0 --ports=80:80 --ports=443:443
export KUBECONFIG=/home/ubuntu/.kube/config
minikube addons enable ingress
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml --server-side --force-conflicts
kubectl get pods -n argocd
sleep 120
kubectl -n kube-system get configmap coredns -o yaml \
  | sed 's|forward \. /etc/resolv\.conf|forward . 1.1.1.1 9.9.9.9|' \
  | kubectl apply -f -
kubectl -n kube-system rollout restart deployment coredns
kubectl -n kube-system rollout status deployment coredns
HELM_BUILDKITE_APT_KEY_ID="DDF78C3E6EBB2D2CC223C95C62BA89D07698DBC6"
sudo apt-get install curl gpg --yes
curl -fsSL https://packages.buildkite.com/helm-linux/helm-debian/gpgkey > "${TMPDIR:-/tmp}/helm.asc"
if [ "$(gpg --import --import-options=show-only --with-colons "${TMPDIR:-/tmp}/helm.asc" \
        | awk -F: '$1 == "fpr" {print $10}' | head -n 1)" != "${HELM_BUILDKITE_APT_KEY_ID}" ]; then
    echo "ERROR: Unexpected Helm APT key ID: potential key compromise"
    exit 1
fi
sudo rm -f /etc/apt/sources.list.d/helm-stable-debian.list /usr/share/keyrings/helm.gpg
sudo install -m 0644 -Dt /etc/apt/keyrings/ "${TMPDIR:-/tmp}/helm.asc"
sudo tee /etc/apt/sources.list.d/helm-stable-debian.sources > /dev/null <<EOF
Types: deb
URIs: https://packages.buildkite.com/helm-linux/helm-debian/any/
Suites: any
Components: main
Signed-By: /etc/apt/keyrings/helm.asc
EOF
sudo apt-get update
sudo apt-get install helm -y
sudo mkdir -p /opt/harbor
sudo chown -R ubuntu:ubuntu /opt/harbor
cd /opt/harbor
helm repo add harbor https://helm.goharbor.io
helm repo update
kubectl create namespace harbor
helm install harbor harbor/harbor --namespace harbor
TOKEN=$(curl -sX PUT "http://169.254.169" -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
PUBLIC_IP=$(curl -sH "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169)
sudo certbot certonly \
  --preferred-profile shortlived \
  --standalone \
  --ip-address $PUBLIC_IP
sudo kubectl create secret tls harbor-cert \
  --cert="/etc/letsencrypt/live/$PUBLIC_IP/fullchain.pem" \
  --key="/etc/letsencrypt/live/$PUBLIC_IP/privkey.pem" \
  -n harbor \
  --dry-run=client -o yaml | kubectl apply -f -
git clone -b development https://github.com/blackmagic-master/harbor-k8s-with-metrics.git
sudo cp harbor-k8s-with-metrics/values.yaml .
sed -i "s/harbor\.mydomain\.com/$PUBLIC_IP/g" values.yaml
helm install harbor harbor/harbor --namespace harbor -f values.yaml
helm status harbor -n harbor