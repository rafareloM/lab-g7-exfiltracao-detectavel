# =============================================================================
# Parte 2/3 - Instancias: gateway, web-dmz, estacao-lan, wazuh
# =============================================================================

# ---- ENIs secundarias do gateway (DMZ e LAN), source/dest check desligado ----
resource "aws_network_interface" "gw_dmz" {
  subnet_id         = aws_subnet.dmz.id
  private_ips       = [var.ips.gw_dmz]
  security_groups   = [aws_security_group.gw_int.id]
  source_dest_check = false
  tags              = { Name = "gw-dmz" }
}

resource "aws_network_interface" "gw_lan" {
  subnet_id         = aws_subnet.lan.id
  private_ips       = [var.ips.gw_lan]
  security_groups   = [aws_security_group.gw_int.id]
  source_dest_check = false
  tags              = { Name = "gw-lan" }
}

# =============================== GATEWAY ======================================
resource "aws_instance" "gateway" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_types.gateway
  key_name                    = var.key_name
  iam_instance_profile        = var.instance_profile
  subnet_id                   = aws_subnet.wan.id
  private_ip                  = var.ips.gw_wan
  associate_public_ip_address = true
  source_dest_check           = false
  vpc_security_group_ids      = [aws_security_group.gw_wan.id]

  user_data = templatefile("${path.module}/userdata/gateway.sh.tftpl", {
    authorized_resolver = var.authorized_resolver
    enable_wazuh        = var.enable_wazuh
    wazuh_manager_ip    = var.ips.wazuh
    nft_base            = file("${path.module}/../gateway/nftables-base.conf")
    nft_mitigated       = file("${path.module}/../mitigation/nftables-g7-mitigated.conf")
    suricata_g7_rules   = file("${path.module}/../gateway/suricata-g7.rules")
    collect_evidence    = file("${path.module}/../gateway/collect_evidence.sh")
    apply_mitigation    = file("${path.module}/../mitigation/apply_mitigation.sh")
    revert_mitigation   = file("${path.module}/../mitigation/revert_mitigation.sh")
    verify_mitigation   = file("${path.module}/../mitigation/verify_mitigation.sh")
  })

  root_block_device {
    volume_size = 16
    volume_type = "gp3"
  }
  tags = { Name = "gateway" }
}

# Anexa DMZ (device_index 1 -> ens6) e LAN (device_index 2 -> ens7)
resource "aws_network_interface_attachment" "gw_dmz" {
  instance_id          = aws_instance.gateway.id
  network_interface_id = aws_network_interface.gw_dmz.id
  device_index         = 1
}
resource "aws_network_interface_attachment" "gw_lan" {
  instance_id          = aws_instance.gateway.id
  network_interface_id = aws_network_interface.gw_lan.id
  device_index         = 2
}

# =============================== WEB-DMZ ======================================
resource "aws_instance" "web_dmz" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_types.web_dmz
  key_name               = var.key_name
  iam_instance_profile   = var.instance_profile
  subnet_id              = aws_subnet.dmz.id
  private_ip             = var.ips.web_dmz
  vpc_security_group_ids = [aws_security_group.dmz.id]

  user_data = templatefile("${path.module}/userdata/web-dmz.sh.tftpl", {
    web_ip = var.ips.web_dmz
  })

  root_block_device {
    volume_size = 16
    volume_type = "gp3"
  }
  tags = { Name = "web-dmz" }

  # Precisa do gateway roteando/NAT para instalar pacotes
  depends_on = [
    aws_network_interface_attachment.gw_dmz,
    aws_network_interface_attachment.gw_lan,
    aws_route.dmz_default
  ]
}

# ============================= ESTACAO-LAN ====================================
resource "aws_instance" "estacao_lan" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_types.estacao_lan
  key_name               = var.key_name
  iam_instance_profile   = var.instance_profile
  subnet_id              = aws_subnet.lan.id
  private_ip             = var.ips.estacao_lan
  vpc_security_group_ids = [aws_security_group.lan.id]

  user_data = templatefile("${path.module}/userdata/estacao-lan.sh.tftpl", {
    gw_lan              = var.ips.gw_lan
    gw_wan              = var.ips.gw_wan
    authorized_resolver = var.authorized_resolver
    web_ip              = var.ips.web_dmz
    env_sh              = file("${path.module}/../attack/env.sh")
    baseline_sh         = file("${path.module}/../attack/00-baseline.sh")
    dns_tunnel_py       = file("${path.module}/../attack/dns_tunnel.py")
    dns_tunnel_dig_sh   = file("${path.module}/../attack/dns_tunnel_dig.sh")
    icmp_covert_py      = file("${path.module}/../attack/icmp_covert.py")
    run_attack_sh       = file("${path.module}/../attack/run_attack.sh")
  })

  root_block_device {
    volume_size = 16
    volume_type = "gp3"
  }
  tags = { Name = "estacao-lan" }

  depends_on = [
    aws_network_interface_attachment.gw_dmz,
    aws_network_interface_attachment.gw_lan,
    aws_route.lan_default
  ]
}

# =============================== WAZUH ========================================
resource "aws_instance" "wazuh" {
  count                  = var.enable_wazuh ? 1 : 0
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_types.wazuh
  key_name               = var.key_name
  iam_instance_profile   = var.instance_profile
  subnet_id              = aws_subnet.lan.id
  private_ip             = var.ips.wazuh
  vpc_security_group_ids = [aws_security_group.lan.id]

  user_data = file("${path.module}/userdata/wazuh.sh")

  root_block_device {
    volume_size = 30
    volume_type = "gp3"
  }
  tags = { Name = "wazuh" }

  depends_on = [
    aws_network_interface_attachment.gw_dmz,
    aws_network_interface_attachment.gw_lan,
    aws_route.lan_default
  ]
}
