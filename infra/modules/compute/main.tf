data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }
}

resource "aws_key_pair" "admin" {
  key_name   = "logiandes-key"
  public_key = var.ssh_public_key
}

# Bastión (único punto SSH)
resource "aws_instance" "bastion" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_type
  subnet_id                   = var.subredes_pub[0]
  vpc_security_group_ids      = [var.sg_bastion_id]
  key_name                    = aws_key_pair.admin.key_name
  associate_public_ip_address = true

  user_data = templatefile(var.cloud_init_path, {
    ssh_public_key = var.ssh_public_key
    node_name      = "bastion-logiandes"
    install_nginx  = false
  })

  tags = { Name = "logiandes-bastion" }
}

# Nodos de aplicación redundantes (1 por subred/zona usando count)
resource "aws_instance" "app" {
  count                  = length(var.subredes_app)
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = var.subredes_app[count.index]
  vpc_security_group_ids = [var.sg_app_id]
  key_name               = aws_key_pair.admin.key_name

  user_data = templatefile(var.cloud_init_path, {
    ssh_public_key = var.ssh_public_key
    node_name      = "nodo-app-${count.index + 1}"
    install_nginx  = true
  })

  tags = { Name = "logiandes-app-${count.index + 1}" }
}

# Application Load Balancer + Target Group con Health Check
resource "aws_lb" "alb" {
  name               = "logiandes-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [var.sg_alb_id]
  subnets            = var.subredes_pub
}

resource "aws_lb_target_group" "app" {
  name     = "logiandes-tg-app"
  port     = 8080
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  health_check {
    path                = var.health_check.path
    port                = "8080"
    interval            = var.health_check.interval
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = var.health_check.unhealthy_threshold
    matcher             = "200"
  }
}

resource "aws_lb_target_group_attachment" "app" {
  count            = length(aws_instance.app)
  target_group_arn = aws_lb_target_group.app.arn
  target_id        = aws_instance.app[count.index].id
  port             = 8080
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.alb.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}