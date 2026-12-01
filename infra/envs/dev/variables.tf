variable "admin_cidr" {
  description = "Tu IP pública actual con /32"
  type        = string
}

variable "ssh_public_key_path" {
  description = "Ruta local a tu llave pública SSH (.pub)"
  type        = string
}

variable "state_passphrase" {
  description = "Frase de cifrado del estado (pasar con TF_VAR_state_passphrase)"
  type        = string
  sensitive   = true
}