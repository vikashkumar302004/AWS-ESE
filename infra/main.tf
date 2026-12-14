terraform {
  required_version = ">= 1.10, < 2.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.100.0"
    }
  }
}

provider "aws" {
  region = "ap-south-1"
}

data "aws_caller_identity" "current" {}

locals {
  environments = toset(["staging", "production"])
}

resource "aws_s3_bucket" "site" {
  for_each = local.environments
  bucket   = "campusflow-${data.aws_caller_identity.current.account_id}-${each.key}"
  tags = {
    Project     = "CampusFlow"
    Environment = each.key
  }
}

resource "aws_s3_bucket_public_access_block" "site" {
  for_each                = aws_s3_bucket.site
  bucket                  = each.value.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "site" {
  for_each = aws_s3_bucket.site
  bucket   = each.value.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_cloudfront_origin_access_control" "site" {
  name                              = "campusflow-site"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_distribution" "site" {
  for_each            = aws_s3_bucket.site
  enabled             = true
  comment             = "CampusFlow ${each.key}"
  default_root_object = "index.html"
  is_ipv6_enabled     = true
  origin {
    domain_name              = each.value.bucket_regional_domain_name
    origin_id                = each.key
    origin_access_control_id = aws_cloudfront_origin_access_control.site.id
  }
  default_cache_behavior {
    target_origin_id       = each.key
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true
    # AWS managed CachingOptimized
    cache_policy_id = "658327ea-f89d-4fab-a63d-7e88639e58f6"
  }
  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }
  viewer_certificate {
    cloudfront_default_certificate = true
  }
  tags = {
    Project     = "CampusFlow"
    Environment = each.key
  }
}

resource "aws_s3_bucket_policy" "site" {
  for_each   = aws_s3_bucket.site
  bucket     = each.value.id
  depends_on = [aws_s3_bucket_public_access_block.site]
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AllowMatchingCloudFrontDistribution"
      Effect    = "Allow"
      Principal = { Service = "cloudfront.amazonaws.com" }
      Action    = "s3:GetObject"
      Resource  = "${each.value.arn}/*"
      Condition = {
        StringEquals = {
          "AWS:SourceArn" = aws_cloudfront_distribution.site[each.key].arn
        }
      }
    }]
  })
}

output "sites" {
  value = {
    for env, distribution in aws_cloudfront_distribution.site : env => {
      url             = "https://${distribution.domain_name}"
      bucket          = aws_s3_bucket.site[env].id
      distribution_id = distribution.id
    }
  }
}
