output "app_url" {
  description = "Where the application is reachable."
  value       = "http://${aws_eip.app.public_ip}"
}

output "public_ip" {
  description = "Fixed public address of the server."
  value       = aws_eip.app.public_ip
}

output "instance_id" {
  description = "ID of the EC2 instance currently serving the app."
  value       = aws_instance.app.id
}

output "image" {
  description = "Docker image the server was told to run."
  value       = var.image
}
