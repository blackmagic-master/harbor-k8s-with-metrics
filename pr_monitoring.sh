#!/usr/bin/env bash
set -Eeuo pipefail
export DEBIAN_FRONTEND=noninteractive

UBUNTU_USER="ubuntu"
UBUNTU_HOME="/home/ubuntu"

sudo apt-get update
sudo apt-get install -y \
    ca-certificates curl git gpg openssl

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

cd /tmp
git clone -b development \
        https://github.com/blackmagic-master/harbor-k8s-with-metrics.git
sudo cp /tmp/harbor-k8s-with-metrics/prometheus.yml /opt/prometheus.yml
sudo chown ubuntu:ubuntu /opt/prometheus.yml
PRIVATE_IP=$(sudo -u ubuntu cat /opt/server_ip)
GRAFANA_USER=$(sudo -u ubuntu cat /opt/grafana_data | grep "USER" | awk -F "=" '{print $2}')
GRAFANA_PASSWORD=$(sudo -u ubuntu cat /opt/grafana_data | grep "PASSWORD" | awk -F "=" '{print $2}')
sudo sed -i "s/REPLACE:9090/$PRIVATE_IP:9100/g" /opt/prometheus.yml
sudo cp /tmp/harbor-k8s-with-metrics/docker-compose.yaml /opt/docker-compose.yaml
sudo chown ubuntu:ubuntu /opt/docker-compose.yaml
sudo sed -i "s/REPLACE_USER/$GRAFANA_USER/g" /opt/docker-compose.yaml
sudo sed -i "s/REPLACE_PASSWORD/$GRAFANA_PASSWORD/g" /opt/docker-compose.yaml
docker compose -f /opt/docker-compose.yaml up -d