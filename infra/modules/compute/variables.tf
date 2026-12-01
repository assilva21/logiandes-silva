variable "vpc_id"          { type = string }
variable "subredes_pub"    { type = list(string) }
variable "subredes_app"    { type = list(string) }
variable "sg_alb_id"       { type = string }
variable "sg_bastion_id"   { type = string }
variable "sg_app_id"       { type = string }
variable "ssh_public_key"  { type = string }
variable "cloud_init_path" { type = string }
variable "instance_type"   { type = string; default = "t3.micro" }

variable "health_check" {
  type = object({
    path                = string
    interval            = number
    unhealthy_threshold = number
  })
}