resource "aws_vpc" "main" {
  cidr_block           = var.cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "logiandes-vpc" }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "logiandes-igw" }
}

# 2 Subredes públicas (requeridas por AWS ALB)
resource "aws_subnet" "publica" {
  count                   = length(var.zonas)
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.cidr, 8, count.index + 1) # 10.0.1.0/24, 10.0.2.0/24
  availability_zone       = var.zonas[count.index]
  map_public_ip_on_launch = true
  tags                    = { Name = "logiandes-pub-${var.zonas[count.index]}" }
}

# 2 Subredes privadas de aplicación (una por zona)
resource "aws_subnet" "app" {
  count             = length(var.zonas)
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.cidr, 8, count.index + 10) # 10.0.10.0/24, 10.0.11.0/24
  availability_zone = var.zonas[count.index]
  tags              = { Name = "logiandes-app-${var.zonas[count.index]}" }
}

# Subred de datos (aislada, sin salida a Internet, reservada para Tarea 3)
resource "aws_subnet" "datos" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.cidr, 8, 20) # 10.0.20.0/24
  availability_zone = var.zonas[0]
  tags              = { Name = "logiandes-datos" }
}

# NAT Gateway para que los nodos privados descarguen Nginx vía cloud-init
resource "aws_eip" "nat" {
  domain = "vpc"
  tags   = { Name = "logiandes-nat-eip" }
}

resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.publica[0].id
  tags          = { Name = "logiandes-nat" }
  depends_on    = [aws_internet_gateway.igw]
}

# Tablas de enrutamiento
resource "aws_route_table" "publica" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
  tags = { Name = "logiandes-rt-publica" }
}

resource "aws_route_table_association" "publica" {
  count          = length(aws_subnet.publica)
  subnet_id      = aws_subnet.publica[count.index].id
  route_table_id = aws_route_table.publica.id
}

resource "aws_route_table" "app" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }
  tags = { Name = "logiandes-rt-app" }
}

resource "aws_route_table_association" "app" {
  count          = length(aws_subnet.app)
  subnet_id      = aws_subnet.app[count.index].id
  route_table_id = aws_route_table.app.id
}

resource "aws_route_table" "datos" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "logiandes-rt-datos-aislada" }
}

resource "aws_route_table_association" "datos" {
  subnet_id      = aws_subnet.datos.id
  route_table_id = aws_route_table.datos.id
}

# --- GRUPOS DE SEGURIDAD (Mínimo Privilegio) ---

resource "aws_security_group" "alb" {
  name        = "logiandes-sg-alb"
  description = "Permite HTTP/HTTPS desde Internet hacia el ALB"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "bastion" {
  name        = "logiandes-sg-bastion"
  description = "SSH exclusivo desde IP del administrador"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "app" {
  name        = "logiandes-sg-app"
  description = "Puerto 8080 solo desde ALB y SSH 22 solo desde Bastion"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }
  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "datos" {
  name        = "logiandes-sg-datos"
  description = "Reservado para PostgreSQL (5432) solo desde nodos app"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }
}