variable "region" {
  description = "Regiao AWS (Learner Lab = us-east-1)"
  type        = string
  default     = "us-east-1"
}

variable "az" {
  description = "AZ unica para todas as subnets (interfaces do gateway na mesma AZ)"
  type        = string
  default     = "us-east-1a"
}

variable "my_ip_cidr" {
  description = "Seu IP publico em /32 (https://checkip.amazonaws.com). Libera SSH/HTTP/Wazuh."
  type        = string
  # Ex.: "203.0.113.45/32"  -> OBRIGATORIO em terraform.tfvars
}

variable "key_name" {
  description = "Key pair ja existente no Learner Lab"
  type        = string
  default     = "vockey"
}

variable "instance_profile" {
  description = "Instance profile ja existente no Learner Lab (acesso SSM/Session Manager)"
  type        = string
  default     = "LabInstanceProfile"
}

variable "authorized_resolver" {
  description = "Resolver DNS autorizado (AmazonProvidedDNS = base da VPC + 2)"
  type        = string
  default     = "10.0.0.2"
}

variable "enable_wazuh" {
  description = "Provisionar a instancia Wazuh (SIEM) automaticamente"
  type        = bool
  default     = true
}

variable "instance_types" {
  description = "Tipos de instancia por papel"
  type        = map(string)
  default = {
    gateway     = "t3.medium"
    web_dmz     = "t3.small"
    estacao_lan = "t3.small"
    wazuh       = "t3.large"
  }
}

# ---- Enderecamento (fixo conforme Partes 1-3) ----
variable "cidr" {
  type = object({
    vpc = string
    wan = string
    dmz = string
    lan = string
  })
  default = {
    vpc = "10.0.0.0/16"
    wan = "10.0.0.0/24"
    dmz = "10.0.1.0/24"
    lan = "10.0.2.0/24"
  }
}

variable "ips" {
  type = object({
    gw_wan      = string
    gw_dmz      = string
    gw_lan      = string
    web_dmz     = string
    estacao_lan = string
    wazuh       = string
  })
  default = {
    gw_wan      = "10.0.0.10"
    gw_dmz      = "10.0.1.10"
    gw_lan      = "10.0.2.10"
    web_dmz     = "10.0.1.20"
    estacao_lan = "10.0.2.20"
    wazuh       = "10.0.2.30"
  }
}
