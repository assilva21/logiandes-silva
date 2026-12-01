output "alb_dns_name"    { value = module.compute.alb_dns_name }
output "bastion_ip"      { value = module.compute.bastion_ip }
output "app_private_ips" { value = module.compute.app_private_ips }