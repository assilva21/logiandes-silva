provider "aws" {
  region = "us-east-1"
}

module "network" {
  source     = "../../modules/network"
  cidr       = "10.0.0.0/16"
  zonas      = ["us-east-1a", "us-east-1b"]
  admin_cidr = var.admin_cidr
}

module "compute" {
  source          = "../../modules/compute"
  vpc_id          = module.network.vpc_id
  subredes_pub    = module.network.subredes_pub
  subredes_app    = module.network.subredes_app
  sg_alb_id       = module.network.sg_alb_id
  sg_bastion_id   = module.network.sg_bastion_id
  sg_app_id       = module.network.sg_app_id
  ssh_public_key  = file(var.ssh_public_key_path)
  cloud_init_path = "${path.module}/cloud-init.yaml"
  health_check    = { path = "/healthz", interval = 10, unhealthy_threshold = 2 }
}