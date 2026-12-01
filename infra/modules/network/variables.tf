variable "cidr" {
  description = "Bloque CIDR principal de la VPC"
  type        = string
}

variable "zonas" {
  description = "Lista de Zonas de Disponibilidad en AWS"
  type        = list(string)
}

variable "admin_cidr" {
  description = "IP pública del administrador con máscara /32 para acceso SSH al bastión"
  type        = string
}