#!/usr/bin/env bash
set -Eeuo pipefail

export DEBIAN_FRONTEND=noninteractive

UBUNTU_USER="ubuntu"
UBUNTU_HOME="/home/ubuntu"
PUBLIC_IP=$(curl -4 -fsS https://api.ipify.org)

echo "======================================"
echo "Provisioning Kubernetes + Harbor"
echo "Public IP: $PUBLIC_IP"
echo "======================================"

sudo apt-get update
sudo apt-get install -y \
    ca-certificates curl git gpg openssl socat

curl -fsSL https://get.docker.com -o /tmp/get-docker.sh
sudo sh /tmp/get-docker.sh
rm -f /tmp/get-docker.sh

sudo systemctl enable --now docker

sudo usermod -aG docker "$UBUNTU_USER"

DOCKER_GID=$(getent group docker | cut -d: -f3)

if [ -z "$DOCKER_GID" ]; then
    echo "ERROR: Docker group not found"
    exit 1
fi

curl -fsSLo /tmp/kubectl \
    "https://dl.k8s.io/release/v1.30.1/bin/linux/amd64/kubectl"

sudo install -m 0755 /tmp/kubectl /usr/local/bin/kubectl

curl -fsSLo /tmp/minikube \
    "https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64"

sudo install -m 0755 /tmp/minikube /usr/local/bin/minikube

rm -f /tmp/kubectl /tmp/minikube

run_ubuntu() {
    sudo -u "$UBUNTU_USER" \
        env HOME="$UBUNTU_HOME" \
        KUBECONFIG="$UBUNTU_HOME/.kube/config" \
        DOCKER_HOST="unix:///var/run/docker.sock" \
        PATH="/usr/local/bin:/usr/bin:/bin" \
        bash -c '
            eval "$(id -Gn | tr " " "\n" | grep -qx docker || true)"
            exec "$@"
        ' _ "$@"
}

run_ubuntu bash -c '
    exec sg docker -c "$*"
' _ true 2>/dev/null || true

echo "Starting Minikube..."

sudo -u "$UBUNTU_USER" \
    sg docker -c \
    "minikube start --driver=docker --force-systemd \
    --listen-address=0.0.0.0"

export KUBECONFIG="$UBUNTU_HOME/.kube/config"

sudo chown -R "$UBUNTU_USER:$UBUNTU_USER" "$UBUNTU_HOME/.kube"

sudo -u "$UBUNTU_USER" \
    sg docker -c "minikube addons enable ingress"

sudo -u "$UBUNTU_USER" \
    kubectl -n kube-system get configmap coredns -o yaml \
    | sed 's|forward \. /etc/resolv\.conf|forward . 1.1.1.1 9.9.9.9|' \
    | sudo -u "$UBUNTU_USER" kubectl apply -f -

sudo -u "$UBUNTU_USER" \
    kubectl -n kube-system rollout restart deployment coredns

sudo -u "$UBUNTU_USER" \
    kubectl -n kube-system rollout status deployment coredns

HELM_BUILDKITE_APT_KEY_ID="DDF78C3E6EBB2D2CC223C95C62BA89D07698DBC6"

curl -fsSL \
    https://packages.buildkite.com/helm-linux/helm-debian/gpgkey \
    -o /tmp/helm.asc

ACTUAL_KEY_ID=$(
    gpg --import --import-options=show-only --with-colons /tmp/helm.asc \
    | awk -F: '$1 == "fpr" {print $10; exit}'
)

if [ "$ACTUAL_KEY_ID" != "$HELM_BUILDKITE_APT_KEY_ID" ]; then
    echo "ERROR: Unexpected Helm APT key ID: $ACTUAL_KEY_ID"
    exit 1
fi

sudo install -d -m 0755 /etc/apt/keyrings
sudo install -m 0644 /tmp/helm.asc /etc/apt/keyrings/helm.asc

sudo rm -f \
    /etc/apt/sources.list.d/helm-stable-debian.list \
    /usr/share/keyrings/helm.gpg

sudo tee /etc/apt/sources.list.d/helm-stable-debian.sources >/dev/null <<EOF
Types: deb
URIs: https://packages.buildkite.com/helm-linux/helm-debian/any/
Suites: any
Components: main
Signed-By: /etc/apt/keyrings/helm.asc
EOF

sudo apt-get update
sudo apt-get install -y helm

rm -f /tmp/helm.asc

sudo mkdir -p /opt/harbor
sudo chown -R "$UBUNTU_USER:$UBUNTU_USER" /opt/harbor

cd /opt/harbor

helm repo add harbor https://helm.goharbor.io
helm repo update

kubectl create namespace harbor \
    --dry-run=client -o yaml | kubectl apply -f -

openssl req -x509 -nodes -newkey rsa:4096 -days 825 \
    -keyout tls.key \
    -out tls.crt \
    -subj "/CN=$PUBLIC_IP" \
    -addext "subjectAltName=IP:$PUBLIC_IP"

if [ ! -d harbor-k8s-with-metrics ]; then
    git clone -b development \
        https://github.com/blackmagic-master/harbor-k8s-with-metrics.git
fi

cp harbor-k8s-with-metrics/values.yaml ./values.yaml

sed -i "s/PUBLIC_IP/$PUBLIC_IP/g" values.yaml

kubectl create secret tls harbor-cert \
    --cert=tls.crt \
    --key=tls.key \
    -n harbor \
    --dry-run=client -o yaml | kubectl apply -f -

helm upgrade --install harbor harbor/harbor \
    --namespace harbor \
    --values values.yaml \
    --wait \
    --timeout 15m

HTTP_Port=$(kubectl describe svc harbor -n harbor 2> /dev/null | grep NodePort | awk '{print $3}' | awk -F '\/' '{print $1}' 2> /dev/null | head -n 1)
HTTPS_Port=$(kubectl describe svc harbor -n harbor 2> /dev/null | grep NodePort | awk '{print $3}' | awk -F '\/' '{print $1}' 2> /dev/null | tail -n 1)
while [ -z "$HTTP_Port" ] || [ -z "$HTTPS_Port" ]; do
    HTTP_Port=$(kubectl describe svc harbor -n harbor 2> /dev/null | grep NodePort | awk '{print $3}' | awk -F '\/' '{print $1}' 2> /dev/null | head -n 1)
    HTTPS_Port=$(kubectl describe svc harbor -n harbor 2> /dev/null | grep NodePort | awk '{print $3}' | awk -F '\/' '{print $1}' 2> /dev/null | tail -n 1)
    sleep 5
done
echo "Harbor HTTP NodePort: $HTTP_Port"
echo "Harbor HTTPS NodePort: $HTTPS_Port"
sudo -u root nohup socat TCP-LISTEN:80,fork,reuseaddr TCP:$(sudo -u ubuntu minikube ip):"$HTTP_Port" &
sudo -u root nohup socat TCP-LISTEN:443,fork,reuseaddr TCP:$(sudo -u ubuntu minikube ip):"$HTTPS_Port" &

sudo useradd --no-create-home --shell /bin/false node_exporter
cd /tmp
wget https://github.com/prometheus/node_exporter/releases/download/v0.18.1/node_exporter-0.18.1.linux-amd64.tar.gz
tar xvf node_exporter-0.18.1.linux-amd64.tar.gz
sudo mv node_exporter-0.18.1.linux-amd64 /opt/node_exporter
sudo chown -R node_exporter:node_exporter /opt/node_exporter
cp /opt/harbor/harbor-k8s-with-metrics/node_exporter.service /etc/systemd/system/node_exporter.service
sudo chown root:root /etc/systemd/system/node_exporter.service
sudo systemctl daemon-reload
sudo systemctl enable --now node_exporter
sudo systemctl start node_exporter