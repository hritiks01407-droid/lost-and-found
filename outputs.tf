output "alb_url" {
  description = "Public URL of the Application Load Balancer"
  value       = "http://${aws_lb.web.dns_name}"
}

output "vpc_id" {
  description = "ID of the custom VPC"
  value       = aws_vpc.main.id
}

output "s3_bucket_name" {
  description = "Name of the S3 bucket for app assets and backups"
  value       = aws_s3_bucket.assets.bucket
}

output "autoscaling_group_name" {
  description = "Name of the Auto Scaling Group"
  value       = aws_autoscaling_group.web.name
}
