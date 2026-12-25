variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "cluster_name" {
  type    = string
  default = "nexus-leo-ebooks"
}

variable "kubernetes_version" {
  type    = string
  default = "1.34"
}

variable "node_group_name" {
  type    = string
  default = "nexus-leo-ebooks-node"
}

variable "node_instance_type" {
  type    = string
  default = "t3.small"
}

variable "node_count" {
  description = "Desired EKS worker nodes for DEV (1 to 3)"
  type        = number
  default     = 1

  validation {
    condition     = var.node_count >= 1 && var.node_count <= 3 && floor(var.node_count) == var.node_count
    error_message = "node_count must be an integer from 1 to 3."
  }
}
