aws_region   = "us-east-1"
project_name = "harbor-k8s-with-metrics"

vpc_cidr           = "10.24.0.0/16"
public_subnet_cidr = "10.24.1.0/24"

# IMPORTANT: replace with your own public IP (curl ifconfig.me)
ssh_allowed_cidrs     = ["0.0.0.0/0"]
kubectl_allowed_cidrs = ["0.0.0.0/0"]

instance_type   =   "c7i-flex.large"
monitoring_instance_type = "t3.micro"
GRAFANA_USER = "admin"
GRAFANA_PASSWORD = "AdmIn0123!"