
output "cluster_id" { value = aws_eks_cluster.this.id }
output "cluster_endpoint" { value = aws_eks_cluster.this.endpoint }
output "cluster_ca_certificate" { value = aws_eks_cluster.this.certificate_authority[0].data }
output "node_group_id" { value = aws_eks_node_group.this.id }
output "oidc_provider_arn" { value = aws_iam_openid_connect_provider.this.arn }

