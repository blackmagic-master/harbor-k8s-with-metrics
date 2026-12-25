resource "aws_security_group" "monitoring" {
  name        = "${var.project_name}-monitoring-sg"
  description = "Allow SSH to the monitoring server"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-monitoring-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "monitoring_ssh" {
  security_group_id = aws_security_group.monitoring.id
  description       = "Allow SSH access"
  from_port         = 22
  to_port           = 22
  ip_protocol       = "tcp"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "monitoring" {
  security_group_id            = aws_security_group.minikube.id
  description                  = "Allow Prometheus access"
  from_port                    = 9100
  to_port                      = 9100
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.monitoring.id
}

resource "aws_vpc_security_group_ingress_rule" "monitoring_prometheus" {
  security_group_id = aws_security_group.monitoring.id
  description       = "Allow Prometheus access"
  from_port         = 9090
  to_port           = 9090
  ip_protocol       = "tcp"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "monitoring_grafana" {
  security_group_id = aws_security_group.monitoring.id
  description       = "Allow Grafana access"
  from_port         = 3000
  to_port           = 3000
  ip_protocol       = "tcp"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "all_out_monitoring" {
  security_group_id = aws_security_group.monitoring.id
  description       = "Allow all outbound traffic"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "tls_private_key" "monitoring_key" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "monitoring_key" {
  key_name   = "monitoring-key"
  public_key = tls_private_key.monitoring_key.public_key_openssh
}

resource "local_file" "private_monitoring_key" {
  content         = tls_private_key.monitoring_key.private_key_pem
  filename        = "monitoringkp.pem"
  file_permission = "0400"
}

resource "aws_instance" "monitoring_vm" {
  ami             = data.aws_ami.ubuntu.id
  instance_type   = var.monitoring_instance_type
  subnet_id       = aws_subnet.public.id
  security_groups = [aws_security_group.monitoring.id]
  key_name        = aws_key_pair.monitoring_key.key_name
  user_data       = file("pr_monitoring.sh")
  root_block_device {
    volume_size = 10
  }
  tags = {
    Name = "monitoring_vm"
  }

  provisioner "remote-exec" {
    inline = [
      "sudo bash -c 'cat > /opt/server_ip <<EOF\n${aws_instance.minikube_vm.private_ip}\nEOF'",
      "sudo bash -c 'cat > /opt/grafana_data <<EOF\nUSER=${var.GRAFANA_USER}\nPASSWORD=${var.GRAFANA_PASSWORD}\nEOF'"
    ]
    connection {
      type        = "ssh"
      user        = "ubuntu"
      host        = self.public_ip
      private_key = tls_private_key.monitoring_key.private_key_pem
    }
  }
}