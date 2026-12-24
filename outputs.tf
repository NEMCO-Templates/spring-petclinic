output "tomcat_server_ip" {
  description = "Public IP address of Tomcat server"
  value       = aws_instance.tomcat_server.public_ip
}

output "tomcat_server_id" {
  description = "EC2 instance ID"
  value       = aws_instance.tomcat_server.id
}
