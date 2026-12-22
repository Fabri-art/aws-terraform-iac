# Infraestructura AWS como Código con Terraform (`aws-terraform-iac`)

Definición declarativa en Terraform de una arquitectura web de alta disponibilidad y componentes serverless sobre **AWS (`us-east-1`)**, preparada para integrar una base de datos Amazon RDS MySQL en subredes privadas y auditada automáticamente con [devsecops-repo-scanner](https://github.com/Fabri-art/devsecops-repo-scanner) (Trivy IaC).

## Arquitectura

```mermaid
flowchart TB
    Internet["Internet"] --> IGW["Fabri-IGW (Internet Gateway)"]
    Internet --> APIGW["Fabri-API-GW (HTTP API v2 - $default)"]

    subgraph VPC["Fabri-VPC (10.0.0.0/16 - us-east-1)"]
        IGW --> ALB["Fabri-ALB (Application Load Balancer - HTTP:80)<br/>SG: Fabri-SG-ALB"]
        ALB --> TG["Fabri-TG-WEB (Target Group HTTP:80)"]

        subgraph PubSubnets["Subredes Públicas (us-east-1a: 10.0.1.0/24 · us-east-1b: 10.0.2.0/24)"]
            TG --> ASG["Fabri-ASG (Min 1 / Des 1 / Max 2)<br/>Launch Template: Amazon Linux 2023 + Nginx (t3.micro)<br/>SG: Fabri-SG-WEB (HTTP + SSH via EC2 Instance Connect)"]
        end

        subgraph PrivSubnets["Subredes Privadas (us-east-1a: 10.0.10.0/24 · us-east-1b: 10.0.11.0/24)"]
            RDSNet["Fabri-RDS-SUBNET-GROUP<br/>SG: Fabri-SG-RDS (TCP 3306 solo desde Fabri-SG-WEB)"]
        end

        ASG -. "Tráfico MySQL 3306 permitido" .-> RDSNet
    end

    subgraph Serverless["Capa Serverless"]
        APIGW --> Lambda["Fabri-Lambda-Function (Python 3.11 · LabRole)"]
        Lambda --> Dynamo["Fabri-DynamoTable (DynamoDB PAY_PER_REQUEST)"]
    end
```

### Recursos reales definidos en Terraform

Los siguientes recursos están declarados en [main.tf](main.tf) (proveedores `hashicorp/aws ~> 5.0` y `hashicorp/archive ~> 2.4` en [versions.tf](versions.tf)):

| Capa | Recursos Terraform reales | Detalle |
| --- | --- | --- |
| **Networking** | `aws_vpc`, `aws_internet_gateway`, 2× `aws_subnet` públicas, 2× `aws_subnet` privadas, 2× `aws_route_table`, 4× `aws_route_table_association` | VPC `10.0.0.0/16` en `us-east-1a` y `us-east-1b`, con enrutamiento público hacia IGW y tabla privada local. |
| **Base de datos (preparación)** | `aws_db_subnet_group.rds`, `aws_security_group.rds` | Agrupa las dos subredes privadas (`10.0.10.0/24` y `10.0.11.0/24`) y restringe el puerto `3306` exclusivamente al Security Group de la capa web. *(La instancia `aws_db_instance` se aprovisionaba en el paso posterior del laboratorio).* |
| **Seguridad de red** | `aws_security_group.alb`, `aws_security_group.web`, `aws_security_group.rds` | `Fabri-SG-ALB` (HTTP 80 público), `Fabri-SG-WEB` (HTTP 80 y SSH 22 limitado al Prefix List oficial de EC2 Instance Connect en `us-east-1`), `Fabri-SG-RDS` (MySQL 3306 solo desde `Fabri-SG-WEB`). |
| **Cómputo y alta disponibilidad** | `aws_lb`, `aws_lb_target_group`, `aws_lb_listener`, `data.aws_ami.amazon_linux_2023`, `aws_launch_template`, `aws_autoscaling_group` | ALB público apuntando a un ASG (`min=1`, `desired=1`, `max=2`, health check `ELB`, instance refresh *Rolling*) con instancias `t3.micro` que instalan Nginx vía `user_data` y publican [scripts/productos.html](scripts/productos.html). |
| **Serverless** | `aws_dynamodb_table`, `data.aws_iam_role.lab_role`, `data.archive_file.lambda_zip`, `aws_lambda_function`, `aws_apigatewayv2_api`, `aws_apigatewayv2_integration`, `aws_apigatewayv2_route`, `aws_apigatewayv2_stage`, `aws_lambda_permission` | API HTTP v2 (`$default`) integrada con Lambda Python 3.11 ([lambda/lambda_function.py](lambda/lambda_function.py)) y tabla DynamoDB en modo `PAY_PER_REQUEST`. |

## Por qué Terraform frente a consola manual y CloudFormation

- **Frente a la consola manual de AWS:** elimina pasos irrepetibles y errores de configuración (*configuration drift*), permite revisar cambios exactos con `terraform plan` antes de tocar recursos reales y destruye el entorno completo en un comando (`terraform destroy`) para controlar costos.
- **Frente a AWS CloudFormation:** HCL resulta más conciso y legible para redes y grupos de seguridad que plantillas extensas en YAML/JSON, ofrece un flujo estándar de validación y formateo (`fmt`, `validate`, `plan`) e integra directamente escáneres IaC como Trivy antes de aplicar cambios, manteniendo la misma herramienta si el entorno crece a otros proveedores.

## Estructura del repositorio

```text
aws-terraform-iac/
├── main.tf                         # Recursos AWS (VPC, SGs, ALB, ASG, DynamoDB, Lambda, API GW)
├── variables.tf                    # Variables de red, región, prefijo y tipo de instancia
├── outputs.tf                      # IDs de red/SGs, DNS del ALB, DB Subnet Group y URL de API GW
├── versions.tf                     # Requisitos de Terraform (>= 1.5.0) y providers
├── terraform.tfvars.example        # Plantilla de variables sin datos sensibles
├── lambda/
│   └── lambda_function.py          # Handler Python 3.11 empaquetado automáticamente por archive_file
├── scripts/
│   ├── Fabri_ASG_user_data_v4.sh   # Script de aprovisionamiento de referencia (Nginx + Flask + Secrets Manager + TLS RDS)
│   └── productos.html              # Vista de catálogo incrustada en Nginx por el Launch Template
└── docs/
    ├── arquitectura.png            # Diagrama de referencia del laboratorio
    └── Evidencia_EC2_RDS.png       # Evidencia de ejecución EC2 + RDS
```

## Uso

1. Copia la plantilla de variables y ajusta valores si es necesario:

```powershell
Copy-Item terraform.tfvars.example terraform.tfvars
```

2. Inicializa proveedores y valida la configuración sin desplegar recursos:

```powershell
terraform init -backend=false
terraform fmt -check
terraform validate
```

3. Previsualiza, despliega o destruye la infraestructura (requiere credenciales AWS configuradas y rol `LabRole` o ajuste del data source IAM):

```powershell
terraform init
terraform plan
terraform apply
terraform destroy
```

### Validaciones ejecutadas en este repositorio

- `terraform fmt -check`: exitoso (`exit 0`).
- `terraform validate` (con `hashicorp/aws v5.100.0` y `hashicorp/archive v2.8.1`): `Success! The configuration is valid.` (`exit 0`).

## Auditoría IaC con `devsecops-repo-scanner` (Trivy)

Comando ejecutado sobre la raíz del proyecto en modo solo lectura:

```powershell
docker run --rm -v "${PWD}:/scan:ro" devsecops-repo-scanner /scan --tools trivy
```

### Resumen real del escaneo

| Severity | Count |
| --- | ---: |
| CRITICAL | 4 |
| HIGH | 5 |
| MEDIUM | 3 |
| LOW | 2 |
| INFO | 0 |

- **Total de hallazgos:** `14` (`trivy`: `ok`)
- **Código de salida:** `1` (bloquea CI/CD por presencia de hallazgos `CRITICAL` y `HIGH`, comportamiento esperado del escáner).

### Detalle de hallazgos reales y plan de endurecimiento para producción

Se conservó la configuración fiel al laboratorio original para documentar de forma transparente la brecha entre un entorno académico y uno productivo:

| Severidad | Regla Trivy | Ubicación | Hallazgo real | Endurecimiento recomendado para producción |
| --- | --- | --- | --- | --- |
| `CRITICAL` | `AWS-0054` | `main.tf:275` | Listener del ALB en HTTP plano (puerto 80). | Agregar certificado ACM, listener HTTPS (443) y redirección `80 -> 443`. |
| `CRITICAL` | `AWS-0104` | `main.tf:152`, `195`, `222` | Reglas `egress` abiertas a `0.0.0.0/0` en `SG-ALB`, `SG-WEB` y `SG-RDS`. | Restringir salida por CIDR/Security Group (en `SG-ALB` solo hacia `SG-WEB:80`; en `SG-RDS` sin salida a Internet). |
| `HIGH` | `AWS-0052` | `main.tf:235` | ALB sin descarte de encabezados inválidos. | Definir `drop_invalid_header_fields = true` en `aws_lb.alb`. |
| `HIGH` | `AWS-0053` | `main.tf:237` | ALB expuesto públicamente (`internal = false`). | Comportamiento intencional como punto de entrada web (documentar excepción o proteger con AWS WAF). |
| `HIGH` | `AWS-0130` | `main.tf:303` | Launch Template sin exigir IMDSv2. | Agregar bloque `metadata_options { http_tokens = "required" }` (el `user_data` ya usa tokens IMDSv2). |
| `HIGH` | `AWS-0164` | `main.tf:30`, `42` | Subredes públicas con `map_public_ip_on_launch = true`. | Mover las instancias EC2 del ASG a subredes privadas detrás del ALB con NAT Gateway / VPC Endpoints. |
| `MEDIUM` | `AWS-0001` | `main.tf:549` | Stage de API Gateway v2 sin *access logging*. | Configurar `access_log_settings` apuntando a un Log Group de CloudWatch. |
| `MEDIUM` | `AWS-0024` | `main.tf:475` | Tabla DynamoDB sin Point-in-Time Recovery (PITR). | Habilitar `point_in_time_recovery { enabled = true }`. |
| `MEDIUM` | `AWS-0178` | `main.tf:6` | VPC sin VPC Flow Logs. | Agregar recurso `aws_flow_log` hacia CloudWatch Logs o S3. |
| `LOW` | `AWS-0025` | `main.tf:475` | DynamoDB sin cifrado con clave KMS administrada por el cliente. | Habilitar `server_side_encryption` con `kms_key_arn` (CMK). |
| `LOW` | `AWS-0066` | `main.tf:503` | Función Lambda sin trazado X-Ray. | Configurar `tracing_config { mode = "Active" }`. |

## Evidencias en `docs/`

- [docs/arquitectura.png](docs/arquitectura.png)
- [docs/Evidencia_EC2_RDS.png](docs/Evidencia_EC2_RDS.png)
