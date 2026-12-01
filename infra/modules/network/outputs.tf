output "vpc_id"        { value = aws_vpc.main.id }
output "subredes_pub"  { value = aws_subnet.publica[*].id }
output "subredes_app"  { value = aws_subnet.app[*].id }
output "subred_datos"  { value = aws_subnet.datos.id }
output "sg_alb_id"     { value = aws_security_group.alb.id }
output "sg_bastion_id" { value = aws_security_group.bastion.id }
output "sg_app_id"     { value = aws_security_group.app.id }