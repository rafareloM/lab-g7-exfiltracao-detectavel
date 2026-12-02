# =============================================================================
# Parte 1 - Security Groups
# Abertos DENTRO da VPC (10.0.0.0/16); fechados para a internet (so My IP).
# Quem filtra entre zonas e o nftables do gateway.
# =============================================================================

# WAN do gateway: SSH, HTTP e Wazuh dashboard apenas do seu IP
resource "aws_security_group" "gw_wan" {
  name        = "lab-sg-gw-wan"
  description = "Interface WAN do gateway (My IP)"
  vpc_id      = aws_vpc.lab.id
  tags        = { Name = "sg-gw-wan" }

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip_cidr]
  }
  ingress {
    description = "HTTP (WAF) via DNAT"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [var.my_ip_cidr]
  }
  ingress {
    description = "Wazuh dashboard via DNAT 8443"
    from_port   = 8443
    to_port     = 8443
    protocol    = "tcp"
    cidr_blocks = [var.my_ip_cidr]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Interfaces internas do gateway (DMZ e LAN): tudo de dentro da VPC
resource "aws_security_group" "gw_int" {
  name        = "lab-sg-gw-int"
  description = "Interfaces DMZ e LAN do gateway"
  vpc_id      = aws_vpc.lab.id
  tags        = { Name = "sg-gw-int" }

  ingress {
    description = "All from VPC"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [var.cidr.vpc]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Servidor web (DMZ)
resource "aws_security_group" "dmz" {
  name        = "lab-sg-dmz"
  description = "Servidor web na DMZ"
  vpc_id      = aws_vpc.lab.id
  tags        = { Name = "sg-dmz" }

  ingress {
    description = "All from VPC"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [var.cidr.vpc]
  }
  ingress {
    description = "HTTP from My IP (DNAT mantem origem)"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [var.my_ip_cidr]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# LAN (estacao e Wazuh)
resource "aws_security_group" "lan" {
  name        = "lab-sg-lan"
  description = "Estacao e Wazuh na LAN"
  vpc_id      = aws_vpc.lab.id
  tags        = { Name = "sg-lan" }

  ingress {
    description = "All from VPC"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [var.cidr.vpc]
  }
  ingress {
    description = "Wazuh dashboard 443 from My IP (DNAT mantem origem)"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [var.my_ip_cidr]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
