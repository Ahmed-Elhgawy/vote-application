output "availability_zones" {
  value = data.aws_availability_zones.availability_zones.names
}

output "vpc_id" {
  value = module.eks_network.vpc_id
}
output "public_subnets_ids" {
  value = module.eks_network.public_subnets
}
output "private_subnets_ids" {
  value = module.eks_network.private_subnets
}

output "cluster_id" {
  value = module.eks_cluster.cluster_id
}
output "cluster_endpoint" {
  value = data.aws_eks_cluster.eks_cluster.endpoint
}
output "cluster_ca_certificate" {
  value     = base64decode(data.aws_eks_cluster.eks_cluster.certificate_authority[0].data)
  sensitive = true
}
output "cluster_auth_token" {
  value     = data.aws_eks_cluster_auth.eks_cluster_auth.token
  sensitive = true
}

# aws eks update-kubeconfig --name ${module.eks_cluster.cluster_id} --region ${var.region}