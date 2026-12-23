# ==============================================================================
# 1. VPC Y REDES (NETWORKING)
# ==============================================================================

# VPC Personalizada
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.name_prefix}VPC"
  }
}

# Internet Gateway para trafico saliente/entrante de subredes publicas
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.name_prefix}IGW"
  }
}

# Subred Publica 1 (AZ: us-east-1a)
resource "aws_subnet" "public_1" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_1_cidr
  availability_zone       = var.availability_zone_1
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.name_prefix}SUBNET-PUBLICA-1"
  }
}

# Subred Publica 2 (AZ: us-east-1b)
resource "aws_subnet" "public_2" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_2_cidr
  availability_zone       = var.availability_zone_2
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.name_prefix}SUBNET-PUBLICA-2"
  }
}

# Tabla de Enrutamiento Publica con ruta 0.0.0.0/0 hacia el Internet Gateway
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name = "${var.name_prefix}RT-PUBLICA"
  }
}

# Asociaciones de la Tabla de Enrutamiento Publica
resource "aws_route_table_association" "public_1" {
  subnet_id      = aws_subnet.public_1.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "public_2" {
  subnet_id      = aws_subnet.public_2.id
  route_table_id = aws_route_table.public.id
}

# Subred Privada 1 (AZ: us-east-1a) - Para RDS MySQL
resource "aws_subnet" "private_1" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.private_subnet_1_cidr
  availability_zone       = var.availability_zone_1
  map_public_ip_on_launch = false

  tags = {
    Name = "${var.name_prefix}SUBNET-PRIVADA-1"
  }
}

# Subred Privada 2 (AZ: us-east-1b) - Para RDS MySQL
resource "aws_subnet" "private_2" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.private_subnet_2_cidr
  availability_zone       = var.availability_zone_2
  map_public_ip_on_launch = false

  tags = {
    Name = "${var.name_prefix}SUBNET-PRIVADA-2"
  }
}

# Tabla de Enrutamiento Privada (Enrutamiento local predeterminado de la VPC)
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.name_prefix}RT-PRIVADA"
  }
}

# Asociaciones de la Tabla de Enrutamiento Privada
resource "aws_route_table_association" "private_1" {
  subnet_id      = aws_subnet.private_1.id
  route_table_id = aws_route_table.private.id
}

resource "aws_route_table_association" "private_2" {
  subnet_id      = aws_subnet.private_2.id
  route_table_id = aws_route_table.private.id
}

# DB Subnet Group en RDS asociando las dos subredes privadas
resource "aws_db_subnet_group" "rds" {
  name        = lower("${var.name_prefix}rds-subnet-group")
  description = "DB Subnet Group para base de datos RDS MySQL en subredes privadas"
  subnet_ids  = [aws_subnet.private_1.id, aws_subnet.private_2.id]

  tags = {
    Name = "${var.name_prefix}RDS-SUBNET-GROUP"
  }
}

# ==============================================================================
# 2. GRUPOS DE SEGURIDAD (SECURITY GROUPS)
# ==============================================================================

# Fabri-SG-ALB: Permite HTTP (80) desde Internet (0.0.0.0/0)
resource "aws_security_group" "alb" {
  name        = "${var.name_prefix}SG-ALB"
  description = "Permite trafico HTTP entrante desde Internet hacia el ALB"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "HTTP desde cualquier origen"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "HTTP saliente unicamente hacia las instancias web dentro de la VPC"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  tags = {
    Name = "${var.name_prefix}SG-ALB"
  }
}

# Fabri-SG-WEB: Permite HTTP desde el ALB y SSH desde EC2 Instance Connect
resource "aws_security_group" "web" {
  name        = "${var.name_prefix}SG-WEB"
  description = "Permite HTTP proveniente de Fabri-SG-ALB y SSH desde EC2 Instance Connect"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "HTTP desde el Application Load Balancer"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  ingress {
    description = "HTTP directo desde cualquier origen (IP publica)"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description     = "SSH desde EC2 Instance Connect (us-east-1)"
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    prefix_list_ids = [var.ec2_instance_connect_prefix_list_id]
  }

  egress {
    description = "MySQL saliente hacia subredes privadas dentro de la VPC"
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  egress {
    description = "HTTPS saliente para repositorios dnf de Amazon Linux 2023 y APIs de AWS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.name_prefix}SG-WEB"
  }
}

# Fabri-SG-RDS: Permite trafico MySQL (puerto 3306) UNICAMENTE desde Fabri-SG-WEB
resource "aws_security_group" "rds" {
  name        = "${var.name_prefix}SG-RDS"
  description = "Permite trafico MySQL 3306 unicamente desde Fabri-SG-WEB"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "MySQL desde la capa web (Fabri-SG-WEB)"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.web.id]
  }

  # Los Security Groups en AWS son stateful: las respuestas hacia Fabri-SG-WEB
  # se permiten automaticamente y RDS no necesita iniciar conexiones salientes.

  tags = {
    Name = "${var.name_prefix}SG-RDS"
  }
}

# ==============================================================================
# 3. COMPUTO Y ALTA DISPONIBILIDAD (CAPA WEB)
# ==============================================================================

# Application Load Balancer (ALB) Publico
resource "aws_lb" "alb" {
  name               = "${var.name_prefix}ALB"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = [aws_subnet.public_1.id, aws_subnet.public_2.id]

  enable_deletion_protection = false
  drop_invalid_header_fields = true

  tags = {
    Name = "${var.name_prefix}ALB"
  }
}

# Target Group HTTP puerto 80 con health check en "/"
resource "aws_lb_target_group" "web" {
  name        = "${var.name_prefix}TG-WEB"
  port        = 80
  protocol    = "HTTP"
  vpc_id      = aws_vpc.main.id
  target_type = "instance"

  health_check {
    enabled             = true
    path                = "/"
    port                = "80"
    protocol            = "HTTP"
    matcher             = "200-399"
    interval            = 20
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  tags = {
    Name = "${var.name_prefix}TG-WEB"
  }
}

# ALB Listener en puerto 80 con redireccion al Target Group
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.alb.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.web.arn
  }
}

# AMI Amazon Linux 2023 mas reciente
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

# Launch Template con Amazon Linux 2023 y User Data para instalar Nginx
resource "aws_launch_template" "web" {
  name_prefix   = "${var.name_prefix}LT-WEB-"
  image_id      = data.aws_ami.amazon_linux_2023.id
  instance_type = var.instance_type

  vpc_security_group_ids = [aws_security_group.web.id]

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  user_data = base64encode(<<-EOF
              #!/bin/bash
              dnf update -y
              dnf install -y nginx
              systemctl enable nginx
              systemctl start nginx

              TOKEN=$(curl -s -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
              INSTANCE_ID=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/instance-id)
              AZ=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/placement/availability-zone)

              cat <<HTML > /usr/share/nginx/html/index.html
              <!DOCTYPE html>
              <html lang="es">
              <head>
                <meta charset="UTF-8">
                <meta name="viewport" content="width=device-width, initial-scale=1.0">
                <title>Fabri - Web Tier</title>
                <style>
                  * { box-sizing: border-box; margin: 0; padding: 0; }
                  body {
                    font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
                    background: radial-gradient(circle at top, #1e293b 0%, #0f172a 100%);
                    color: #f8fafc;
                    min-height: 100vh;
                    display: flex;
                    justify-content: center;
                    align-items: center;
                    padding: 20px;
                  }
                  .card {
                    background: rgba(30, 41, 59, 0.85);
                    backdrop-filter: blur(12px);
                    border: 1px solid rgba(255, 255, 255, 0.1);
                    border-radius: 16px;
                    padding: 40px;
                    max-width: 650px;
                    width: 100%;
                    box-shadow: 0 20px 40px rgba(0, 0, 0, 0.5);
                    text-align: center;
                  }
                  .status-pill {
                    display: inline-block;
                    padding: 6px 16px;
                    border-radius: 9999px;
                    font-size: 0.85rem;
                    font-weight: 700;
                    letter-spacing: 0.05em;
                    background: #10b981;
                    color: #ffffff;
                    margin-bottom: 20px;
                  }
                  h1 { font-size: 2.2rem; color: #38bdf8; margin-bottom: 12px; }
                  p { color: #94a3b8; font-size: 1.05rem; line-height: 1.6; margin-bottom: 24px; }
                  .grid {
                    display: grid;
                    grid-template-columns: 1fr 1fr;
                    gap: 16px;
                    text-align: left;
                    margin-top: 15px;
                  }
                  .item {
                    background: rgba(15, 23, 42, 0.7);
                    padding: 16px;
                    border-radius: 10px;
                    border: 1px solid #334155;
                  }
                  .item-title { font-size: 0.75rem; text-transform: uppercase; color: #64748b; font-weight: 700; }
                  .item-val { font-size: 1rem; color: #e2e8f0; font-family: monospace; margin-top: 4px; word-break: break-all; }
                </style>
              </head>
              <body>
                <div class="card">
                  <div class="status-pill">&#x2714; EC2 & NGINX OPERACIONAL</div>
                  <h1>Fabri Web Infrastructure</h1>
                  <p>Arquitectura previa para AWS RDS MySQL desplegada exitosamente mediante Terraform.</p>
                  <div class="grid">
                    <div class="item">
                      <div class="item-title">Instance ID</div>
                      <div class="item-val">$INSTANCE_ID</div>
                    </div>
                    <div class="item">
                      <div class="item-title">Zona de Disponibilidad</div>
                      <div class="item-val">$AZ</div>
                    </div>
                    <div class="item">
                      <div class="item-title">Security Group</div>
                      <div class="item-val">Fabri-SG-WEB</div>
                    </div>
                    <div class="item">
                      <div class="item-title">Destino Base de Datos</div>
                      <div class="item-val">Fabri-SG-RDS (3306)</div>
                    </div>
                  </div>
                  <div style="margin-top: 25px;">
                    <a href="/productos.html" style="display: inline-block; background: #0284c7; color: white; padding: 10px 20px; border-radius: 8px; text-decoration: none; font-weight: 600;">Ver Catálogo de Productos &rarr;</a>
                  </div>
                </div>
              </body>
              </html>
              HTML

              echo "${base64encode(file("${path.module}/scripts/productos.html"))}" | base64 -d > /usr/share/nginx/html/productos.html
              EOF
  )

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = "${var.name_prefix}EC2-WEB"
    }
  }

  tags = {
    Name = "${var.name_prefix}LT-WEB"
  }
}

# Auto Scaling Group (ASG) configurado (Min: 1, Max: 2, Deseado: 1)
resource "aws_autoscaling_group" "asg" {
  name                = "${var.name_prefix}ASG"
  min_size            = 1
  max_size            = 2
  desired_capacity    = 1
  vpc_zone_identifier = [aws_subnet.public_1.id, aws_subnet.public_2.id]
  target_group_arns   = [aws_lb_target_group.web.arn]

  health_check_type         = "ELB"
  health_check_grace_period = 300

  launch_template {
    id      = aws_launch_template.web.id
    version = "$Latest"
  }

  enabled_metrics = [
    "GroupMinSize",
    "GroupMaxSize",
    "GroupDesiredCapacity",
    "GroupInServiceInstances",
    "GroupPendingInstances",
    "GroupStandbyInstances",
    "GroupTerminatingInstances",
    "GroupTotalInstances"
  ]

  tag {
    key                 = "Name"
    value               = "${var.name_prefix}EC2-ASG"
    propagate_at_launch = true
  }

  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 50
    }
  }
}

# ==============================================================================
# 4. COMPONENTES SERVERLESS ADICIONALES
# ==============================================================================

# DynamoDB en modo On-Demand (PAY_PER_REQUEST)
resource "aws_dynamodb_table" "dynamo" {
  name         = "${var.name_prefix}DynamoTable"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }

  point_in_time_recovery {
    enabled = true
  }

  tags = {
    Name = "${var.name_prefix}DynamoTable"
  }
}

# Rol de IAM para la ejecucion de la funcion Lambda (Usa LabRole en entornos AWS Academy / Vocareum)
data "aws_iam_role" "lab_role" {
  name = "LabRole"
}

# Empaquetado automatico del codigo Python en un archivo ZIP
data "archive_file" "lambda_zip" {
  type        = "zip"
  source_file = "${path.module}/lambda/lambda_function.py"
  output_path = "${path.module}/lambda/lambda_function.zip"
}

# Funcion AWS Lambda en Python
resource "aws_lambda_function" "lambda" {
  function_name    = "${var.name_prefix}Lambda-Function"
  role             = data.aws_iam_role.lab_role.arn
  handler          = "lambda_function.lambda_handler"
  runtime          = "python3.11"
  filename         = data.archive_file.lambda_zip.output_path
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256

  environment {
    variables = {
      TABLE_NAME = aws_dynamodb_table.dynamo.name
    }
  }

  tags = {
    Name = "${var.name_prefix}Lambda-Function"
  }
}

# API Gateway (HTTP API v2)
resource "aws_apigatewayv2_api" "http_api" {
  name          = "${var.name_prefix}API-GW"
  protocol_type = "HTTP"

  tags = {
    Name = "${var.name_prefix}API-GW"
  }
}

# Integracion HTTP API con Lambda
resource "aws_apigatewayv2_integration" "lambda" {
  api_id                 = aws_apigatewayv2_api.http_api.id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_function.lambda.invoke_arn
  integration_method     = "POST"
  payload_format_version = "2.0"
}

# Ruta predeterminada ($default) para recibir cualquier peticion
resource "aws_apigatewayv2_route" "default" {
  api_id    = aws_apigatewayv2_api.http_api.id
  route_key = "$default"
  target    = "integrations/${aws_apigatewayv2_integration.lambda.id}"
}

# Stage de despliegue automatico ($default)
resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.http_api.id
  name        = "$default"
  auto_deploy = true
}

# Permiso para que API Gateway pueda invocar la funcion Lambda
resource "aws_lambda_permission" "api_gw" {
  statement_id  = "AllowExecutionFromAPIGateway"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.lambda.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.http_api.execution_arn}/*/*"
}
