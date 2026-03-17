# ============================================================================
# Variables
# ============================================================================

variable "project_prefix" {
  description = "Prefixo identificador do projeto"
  type        = string
}

variable "aws_region" {
  description = "Região AWS"
  type        = string
}

variable "ses_email_arn" {
  description = "ARN do SES verified email/domain para envio de emails do Cognito"
  type        = string
}

variable "ses_from_email" {
  description = "Email remetente para mensagens do Cognito"
  type        = string
}

variable "seed_users" {
  description = "List of emails to pre-register in Cognito with a temporary password"
  type        = list(string)
  default     = []
}
