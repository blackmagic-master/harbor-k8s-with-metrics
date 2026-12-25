# Harbor on Minikube with Prometheus and Grafana on AWS

Terraform provisions an AWS network and two Ubuntu EC2 instances. The first runs a single-node Minikube cluster with Harbor installed by Helm. The second runs Prometheus and Grafana with Docker Compose and collects host metrics from the Harbor instance using Prometheus Node Exporter.

## Architecture

- **Harbor host:** Docker, Minikube, Kubernetes, Helm, Harbor, and Node Exporter.
- **Monitoring host:** Docker Compose, Prometheus, and Grafana.
- **AWS infrastructure:** VPC, public subnet, internet gateway, route table, security groups, EC2 instances, and generated SSH key pairs.
- **Metrics flow:** Prometheus on the monitoring host scrapes Node Exporter on the Harbor host over TCP port 9100.

## Tools and languages

- **Terraform / HCL:** AWS infrastructure, provider configuration, variables, and outputs.
- **Bash:** EC2 bootstrap scripts (`pr_harbor.sh` and `pr_monitoring.sh`).
- **YAML:** Harbor Helm values, Prometheus configuration, and Docker Compose.
- **Services and tools:** AWS, Ubuntu, Docker, Kubernetes, Minikube, Helm, Harbor, Prometheus, Grafana, and Node Exporter.

## Prerequisites

- An AWS account and credentials available to Terraform (for example, through the AWS CLI credential chain).
- Terraform 1.5 or later.
- Network access to the deployed instance addresses.

## Configure and deploy

1. Review `variables.tf` and configure the desired AWS region, instance sizes, and allowed source CIDRs. In particular, restrict access to trusted IP addresses before deploying.
2. Set strong, unique Harbor and Grafana credentials using the project’s configuration. Do not put real credentials in source control or publish Terraform state; state can contain secrets.
3. Configure the Harbor public address in `values.yaml` as required by the chart. The bootstrap script generates a self-signed TLS certificate for the Harbor host’s public IP.
4. From the project directory, run:

   ```sh
   terraform init
   terraform validate
   terraform plan
   terraform apply
   ```

Terraform creates SSH private keys in the project directory: `minikubekp.pem` and `monitoringkp.pem`. Keep them private. Bootstrap scripts run when the instances start, so allow time for installation to finish after `terraform apply`.

## Ports and access

| Resource | Address | TCP port | Purpose |
|---|---|---:|---|
| Harbor | `https://<harbor_public_ip>` | 443 | Harbor web UI and registry over TLS |
| Harbor | `http://<harbor_public_ip>` | 80 | Harbor HTTP endpoint |
| Harbor host | `<harbor_public_ip>` | 22 | SSH |
| Node Exporter | Harbor host’s private IP | 9100 | Host metrics; permitted from the monitoring security group |
| Prometheus | `http://<monitoring_public_ip>:9090` | 9090 | Prometheus UI |
| Grafana | `http://<monitoring_public_ip>:3000` | 3000 | Grafana UI |
| Monitoring host | `<monitoring_public_ip>` | 22 | SSH |

Get the instance addresses from Terraform:

```sh
terraform output -raw harbor_public_ip
terraform output -raw monitoring_public_ip
```

Open Harbor at `https://<harbor_public_ip>` and sign in as `admin` with the Harbor admin password configured for the deployment. The TLS certificate is self-signed, so browsers and clients may require trusting the certificate or CA certificate provided by Harbor.

Open Grafana at `http://<monitoring_public_ip>:3000` and sign in with the configured Grafana username and password. Prometheus is available at `http://<monitoring_public_ip>:9090`.

SSH to either host using its generated key:

```sh
ssh -i minikubekp.pem ubuntu@<harbor_public_ip>
ssh -i monitoringkp.pem ubuntu@<monitoring_public_ip>
```

On the Harbor host, use `kubectl` to inspect the cluster and Harbor resources:

```sh
kubectl get nodes
kubectl get pods -n harbor
```

## Security notes

- The current security group rules allow SSH, Prometheus (9090), and Grafana (3000) from `0.0.0.0/0`. Restrict these rules to trusted source IPs before using the deployment; do not expose monitoring or SSH publicly unless that is intentional.
- The Harbor host’s permitted CIDRs and ports are configurable, but the defaults allow public access to ports 22, 80, and 443. Kubernetes API access is not opened as a separate port by this configuration.
- Replace example or default credentials before deployment. Keep credential files, generated private keys, and Terraform state private.
- Harbor’s generated self-signed certificate is tied to the public IP. Use a trusted certificate and a stable DNS name for production.

## Author

Created by BlackMagic-Master

Szymon G.
