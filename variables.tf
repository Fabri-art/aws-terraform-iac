variable "aws_region" {
  description = "Region de AWS donde se desplegara la infraestructura"
  type        = string
  default     = "us-east-1"
}

variable "name_prefix" {
  description = "Prefijo obligatorio para el nombrado de todos los recursos"
  type        = string
  default     = "Fabri-"
}

variable "vpc_cidr" {
  description = "Bloque CIDR para la VPC personalizada"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_1_cidr" {
  description = "CIDR para la Subred Publica 1"
  type        = string
  default     = "10.0.1.0/24"
}

variable "public_subnet_2_cidr" {
  description = "CIDR para la Subred Publica 2"
  type        = string
  default     = "10.0.2.0/24"
}

variable "private_subnet_1_cidr" {
  description = "CIDR para la Subred Privada 1 (RDS)"
  type        = string
  default     = "10.0.10.0/24"
}

variable "private_subnet_2_cidr" {
  description = "CIDR para la Subred Privada 2 (RDS)"
  type        = string
  default     = "10.0.11.0/24"
}

variable "availability_zone_1" {
  description = "Zona de disponibilidad 1"
  type        = string
  default     = "us-east-1a"
}

variable "availability_zone_2" {
  description = "Zona de disponibilidad 2"
  type        = string
  default     = "us-east-1b"
}

variable "ec2_instance_connect_prefix_list_id" {
  description = "Prefix List ID oficial de EC2 Instance Connect para us-east-1"
  type        = string
  default     = "pl-0e4bcff02b13bef1e"
}

variable "instance_type" {
  description = "Tipo de instancia EC2 para la capa web"
  type        = string
  default     = "t3.micro"
}
