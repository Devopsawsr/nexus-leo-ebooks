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
  description = "Number of EKS worker nodes for the DEV lab (1 or 2)"
  type        = number
  default     = 1

  validation {
    condition     = contains([1, 2], var.node_count)
    error_message = "node_count must be either 1 or 2."
  }
}
