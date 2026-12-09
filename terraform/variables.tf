variable "aws_region" {
  description = "AWS region for HCLS Genomics API deployment"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
  default     = "prod"
}

variable "vpc_cidr" {
  description = "CIDR block for isolated HCLS VPC"
  type        = string
  default     = "10.20.0.0/16"
}

variable "db_master_username" {
  description = "Master username for Aurora PostgreSQL (pgvector)"
  type        = string
  default     = "genomics_admin"
}

