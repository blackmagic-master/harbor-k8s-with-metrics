variable "aws_region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Name prefix used for all resources"
  type        = string
  default     = "minikube"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.24.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR block for the public subnet"
  type        = string
  default     = "10.24.1.0/24"
}

variable "availability_zone" {
  description = "Availability zone for the subnet (leave empty to use the first AZ in the region)"
  type        = string
  default     = ""
}

variable "ssh_allowed_cidrs" {
  description = "CIDR blocks allowed to SSH into the server"
  type        = list(string)
  default     = ["0.0.0.0/0"] # restrict to your IP, e.g. ["203.0.113.10/32"]
}

variable "kubectl_allowed_cidrs" {
  description = "CIDR blocks allowed to reach the Kubernetes API (kubectl)"
  type        = list(string)
  default     = ["0.0.0.0/0"] # restrict to your IP, e.g. ["203.0.113.10/32"]
}

variable "kubectl_ports" {
  description = "Ports allowed for kubectl access"
  type        = list(number)
  default     = [80, 443, 22]
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "c7i-flex.large"
}

variable "monitoring_instance_type" {
  description = "EC2 instance type for monitoring server"
  type        = string
  default     = "t3.micro"
}

variable "GRAFANA_USER" {
  description = "Grafana admin username"
  type        = string
  default     = "admin"
}

variable "GRAFANA_PASSWORD" {
  description = "Grafana admin password"
  type        = string
  default     = "AdmIn0123!"
}