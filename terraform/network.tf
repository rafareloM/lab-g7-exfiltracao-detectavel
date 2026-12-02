# =============================================================================
# Parte 1 - Rede: VPC, subnets, IGW e route tables
# =============================================================================

# AMI Ubuntu Server 24.04 LTS (Canonical) - x86_64
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd*/ubuntu-noble-24.04-amd64-server-*"]
  }
  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

resource "aws_vpc" "lab" {
  cidr_block           = var.cidr.vpc
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "lab-sec-vpc" }
}

resource "aws_subnet" "wan" {
  vpc_id                  = aws_vpc.lab.id
  cidr_block              = var.cidr.wan
  availability_zone       = var.az
  map_public_ip_on_launch = true
  tags                    = { Name = "lab-wan" }
}

resource "aws_subnet" "dmz" {
  vpc_id            = aws_vpc.lab.id
  cidr_block        = var.cidr.dmz
  availability_zone = var.az
  tags              = { Name = "lab-dmz" }
}

resource "aws_subnet" "lan" {
  vpc_id            = aws_vpc.lab.id
  cidr_block        = var.cidr.lan
  availability_zone = var.az
  tags              = { Name = "lab-lan" }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.lab.id
  tags   = { Name = "lab-igw" }
}

# ---- Route tables ----
# WAN -> Internet Gateway
resource "aws_route_table" "wan" {
  vpc_id = aws_vpc.lab.id
  tags   = { Name = "rt-wan" }
}
resource "aws_route" "wan_default" {
  route_table_id         = aws_route_table.wan.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.igw.id
}
resource "aws_route_table_association" "wan" {
  subnet_id      = aws_subnet.wan.id
  route_table_id = aws_route_table.wan.id
}

# DMZ -> gateway (ENI gw-dmz). Rota /24 p/ LAN tambem passa pelo gateway.
resource "aws_route_table" "dmz" {
  vpc_id = aws_vpc.lab.id
  tags   = { Name = "rt-dmz" }
}
resource "aws_route" "dmz_default" {
  route_table_id         = aws_route_table.dmz.id
  destination_cidr_block = "0.0.0.0/0"
  network_interface_id   = aws_network_interface.gw_dmz.id
}
resource "aws_route" "dmz_to_lan" {
  route_table_id         = aws_route_table.dmz.id
  destination_cidr_block = var.cidr.lan
  network_interface_id   = aws_network_interface.gw_dmz.id
}
resource "aws_route_table_association" "dmz" {
  subnet_id      = aws_subnet.dmz.id
  route_table_id = aws_route_table.dmz.id
}

# LAN -> gateway (ENI gw-lan). Rota /24 p/ DMZ tambem passa pelo gateway.
resource "aws_route_table" "lan" {
  vpc_id = aws_vpc.lab.id
  tags   = { Name = "rt-lan" }
}
resource "aws_route" "lan_default" {
  route_table_id         = aws_route_table.lan.id
  destination_cidr_block = "0.0.0.0/0"
  network_interface_id   = aws_network_interface.gw_lan.id
}
resource "aws_route" "lan_to_dmz" {
  route_table_id         = aws_route_table.lan.id
  destination_cidr_block = var.cidr.dmz
  network_interface_id   = aws_network_interface.gw_lan.id
}
resource "aws_route_table_association" "lan" {
  subnet_id      = aws_subnet.lan.id
  route_table_id = aws_route_table.lan.id
}
