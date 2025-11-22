variable "region" {
  description = "value of the region"
  type        = string
}

variable "cidr_block" {
  description = "value of the CIDR block for the VPC"
  type        = string
}

variable "num_public_subnets" {
  description = "Number of public subnets to create"
  type        = number
}
variable "num_private_subnets" {
  description = "Number of private subnets to create"
  type        = number
}

variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
}

variable "instance_type" {
  description = "Instance type for the EKS node group"
  type        = list(string)
}
