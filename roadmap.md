# Roadmap de Infraestructura y DevOps: uc-infra (v0.1.x)

Este repositorio gestiona toda la nube (AWS), despliegues y pipelines de Universal Clipboard utilizando una arquitectura JSON-Driven con Terraform.

## 🏗 Fase 1: Fundamentos y GitOps (v0.1.0)
- 1.1 Creacion de la Organizacion en GitHub y migracion de repositorios. [COMPLETADO]
- 1.2 Setup del Backend de Terraform (S3 + DynamoDB para tfstate). [COMPLETADO]
- 1.3 Diseno del motor JSON-Driven (`main.tf` + `infra.json`). [COMPLETADO]
- 1.4 Pipeline base de GitHub Actions para `terraform plan` y `terraform apply`. [PENDIENTE]

## 📦 Fase 2: Dockerizacion y Registry (v0.1.1)
- 2.1 Creacion de `Dockerfile` para `uc-server` (Multi-stage build en Go). [PENDIENTE]
- 2.2 Definicion de repositorios ECR en `infra.json` y aplicacion via pipeline. [PENDIENTE]
- 2.3 Pipeline en `uc-server` para construir y pushear imagen a ECR al commitear. [PENDIENTE]

## 🌐 Fase 3: Despliegue de Aplicaciones (v0.1.2)
- 3.1 **Web App:** Compilacion del frontend de Svelte para web estatica. [PENDIENTE]
- 3.2 Provisionamiento de S3 + CloudFront via `infra.json` para hostear la Web App. [PENDIENTE]
- 3.3 **Servidor:** Provisionamiento de instancia EC2 via `infra.json` con UserData (Script de arranque que hace pull de ECR y levanta el contenedor). [PENDIENTE]
- 3.4 Configuracion de Secretos Dinamicos (AWS Parameter Store / GitHub Secrets). [PENDIENTE]
