output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.this.id
}

output "vpc_cidr" {
  description = "CIDR block of the VPC"
  value       = aws_vpc.this.cidr_block
}

output "public_subnet_ids" {
  description = "IDs of the public subnets"
  value       = aws_subnet.public[*].id
}


output "private_subnets_id" {
  description = "IDs of the privatee subnets"
  value       = aws_subnet.private[*].id
}

output "nat_public_ip" {
  description = "Elastic IP of NAT gateway"
  value       = aws_eip.nat.public_ip
}
