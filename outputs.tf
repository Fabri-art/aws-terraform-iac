# ==============================================================================
# OUTPUTS OBLIGATORIOS Y RECOMENDADOS
# ==============================================================================

output "vpc_id" {
  description = "ID de la VPC creada"
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "IDs de las subredes publicas creadas"
  value = {
    subnet_publica_1 = aws_subnet.public_1.id
    subnet_publica_2 = aws_subnet.public_2.id
  }
}

output "private_subnet_ids" {
  description = "IDs de las subredes privadas destinadas a RDS MySQL"
  value = {
    subnet_privada_1 = aws_subnet.private_1.id
    subnet_privada_2 = aws_subnet.private_2.id
  }
}

output "security_group_alb_id" {
  description = "ID del Security Group del ALB (Fabri-SG-ALB)"
  value       = aws_security_group.alb.id
}

output "security_group_web_id" {
  description = "ID del Security Group de la capa web (Fabri-SG-WEB)"
  value       = aws_security_group.web.id
}

output "security_group_rds_id" {
  description = "ID del Security Group para la base de datos RDS MySQL (Fabri-SG-RDS)"
  value       = aws_security_group.rds.id
}

output "alb_dns_name" {
  description = "DNS publico del Application Load Balancer"
  value       = aws_lb.alb.dns_name
}

output "alb_url" {
  description = "URL accesible via navegador para probar la capa web"
  value       = "http://${aws_lb.alb.dns_name}"
}

output "rds_db_subnet_group_name" {
  description = "Nombre del DB Subnet Group creado para usar en la creacion manual de RDS"
  value       = aws_db_subnet_group.rds.name
}

output "dynamodb_table_name" {
  description = "Nombre de la tabla DynamoDB creada"
  value       = aws_dynamodb_table.dynamo.name
}

output "lambda_function_name" {
  description = "Nombre de la funcion Lambda desplegada"
  value       = aws_lambda_function.lambda.function_name
}

output "api_gateway_url" {
  description = "Endpoint publico del API Gateway HTTP"
  value       = aws_apigatewayv2_stage.default.invoke_url
}
