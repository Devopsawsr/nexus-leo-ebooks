variable "aws_region" {
  description = "Region containing the existing Nexus Leo EKS cluster."
  type        = string
  default     = "us-east-1"
}

variable "cluster_name" {
  description = "Existing cluster to inspect; this configuration never creates or imports it."
  type        = string
  default     = "nexus-leo-ebooks"
}

variable "vpc_id" {
  description = "Expected existing VPC."
  type        = string
  default     = "vpc-02636bdaae6921754"
}

variable "alb_subnet_ids" {
  description = "Existing ALB subnets in different Availability Zones."
  type        = list(string)
  default = [
    "subnet-08c0f9ebfeace6953",
    "subnet-00883fbe8bd379a89",
  ]

  validation {
    condition     = length(var.alb_subnet_ids) >= 2 && length(distinct(var.alb_subnet_ids)) == length(var.alb_subnet_ids)
    error_message = "Supply at least two distinct ALB subnet IDs."
  }
}

variable "controller_role_name" {
  description = "Existing eksctl-created IRSA role; do not create a second role."
  type        = string
  default     = "NexusLeoAWSLoadBalancerControllerRole"
}

variable "controller_policy_arn" {
  description = "Existing managed IAM policy attached to the controller role."
  type        = string
  default     = "arn:aws:iam::981625497990:policy/AWSLoadBalancerControllerIAMPolicy"
}
