output "vpc_id" {
  value = aws_vpc.main.id
}

output "public_subnet_id" {
  description = "Use this as subnet_id when launching the EC2 instance"
  value       = aws_subnet.public.id
}

output "security_group_id" {
  description = "Use this in vpc_security_group_ids when launching the EC2 instance"
  value       = aws_security_group.minikube.id
}

output "internet_gateway_id" {
  value = aws_internet_gateway.igw.id
}

output "route_table_id" {
  value = aws_route_table.public.id
}

output "ec2_instance_id" {
  description = "Use this to reference the launched EC2 instance"
  value       = aws_instance.minikube_vm.id
}

output "mailu_public_ip" {
  description = "Public IPv4 address for HTTP/HTTPS access"
  value       = aws_instance.minikube_vm.public_ip
}

output "key_pair_name" {
  description = "Use this to reference the key pair"
  value       = aws_key_pair.minikube_key.key_name
}