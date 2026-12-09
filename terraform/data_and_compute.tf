resource "aws_s3_bucket" "genomics_docs" {
  bucket_prefix = "hcls-genomics-docs-"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "genomics_docs_sse" {
  bucket = aws_s3_bucket.genomics_docs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "genomics_docs_block" {
  bucket                  = aws_s3_bucket.genomics_docs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_ecr_repository" "api" {
  name                 = "hcls-genomics-api"
  image_tag_mutability = "IMMUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_db_subnet_group" "data" {
  name       = "hcls-data-subnet-group-${var.environment}"
  subnet_ids = aws_subnet.private_data[*].id
}

resource "aws_security_group" "db_sg" {
  name        = "hcls-aurora-sg-${var.environment}"
  description = "Allow PostgreSQL access only from private ECS app subnets"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = aws_subnet.private_app[*].cidr_block
  }
}

resource "aws_rds_cluster" "aurora_pgvector" {
  cluster_identifier          = "hcls-genomics-aurora-${var.environment}"
  engine                      = "aurora-postgresql"
  engine_mode                 = "provisioned"
  engine_version              = "16.4"
  database_name               = "genomics"
  master_username             = var.db_master_username
  manage_master_user_password = true
  storage_encrypted           = true
  db_subnet_group_name        = aws_db_subnet_group.data.name
  vpc_security_group_ids      = [aws_security_group.db_sg.id]
  skip_final_snapshot         = true

  serverlessv2_scaling_configuration {
    min_capacity = 0.5
    max_capacity = 4.0
  }
}

resource "aws_rds_cluster_instance" "aurora_instance" {
  cluster_identifier = aws_rds_cluster.aurora_pgvector.id
  instance_class     = "db.serverless"
  engine             = aws_rds_cluster.aurora_pgvector.engine
  engine_version     = aws_rds_cluster.aurora_pgvector.engine_version
}

resource "aws_elasticache_subnet_group" "redis" {
  name       = "hcls-redis-subnet-group-${var.environment}"
  subnet_ids = aws_subnet.private_data[*].id
}

resource "aws_security_group" "redis_sg" {
  name        = "hcls-redis-sg-${var.environment}"
  description = "Allow Redis access only from private ECS app subnets"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 6379
    to_port     = 6379
    protocol    = "tcp"
    cidr_blocks = aws_subnet.private_app[*].cidr_block
  }
}

resource "aws_elasticache_replication_group" "rag_cache" {
  replication_group_id       = "hcls-rag-cache-${var.environment}"
  description                = "Semantic and prompt cache for Bedrock RAG queries"
  node_type                  = "cache.t4g.micro"
  num_cache_clusters         = 1
  port                       = 6379
  at_rest_encryption_enabled = true
  transit_encryption_enabled = true
  subnet_group_name          = aws_elasticache_subnet_group.redis.name
  security_group_ids         = [aws_security_group.redis_sg.id]
}

resource "aws_cloudwatch_log_group" "api_logs" {
  name              = "/ecs/hcls-genomics-api-${var.environment}"
  retention_in_days = 30
}

resource "aws_ecs_cluster" "main" {
  name = "hcls-genomics-cluster-${var.environment}"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }
}

