output "gateway_public_ip" {
  description = "IP publico do gateway (muda a cada Start Lab). Use no arquivo hosts e no SSH."
  value       = aws_instance.gateway.public_ip
}

output "ssh_gateway" {
  value = "ssh -i labsuser.pem ubuntu@${aws_instance.gateway.public_ip}"
}

output "hosts_line" {
  description = "Linha para o seu arquivo hosts (www.lab.local)"
  value       = "${aws_instance.gateway.public_ip} www.lab.local"
}

output "wazuh_dashboard" {
  description = "Dashboard do Wazuh via DNAT 8443 -> wazuh:443"
  value       = var.enable_wazuh ? "https://${aws_instance.gateway.public_ip}:8443" : "wazuh desabilitado"
}

output "gateway_id" {
  description = "ID da instancia gateway criada por este Terraform"
  value       = aws_instance.gateway.id
}
output "estacao_lan_id" {
  value = aws_instance.estacao_lan.id
}
output "web_dmz_id" {
  value = aws_instance.web_dmz.id
}
output "wazuh_id" {
  value = var.enable_wazuh ? aws_instance.wazuh[0].id : "desabilitado"
}

output "estacao_lan_ip" {
  description = "Origem dos ataques (acesso via SSM Session Manager)"
  value       = aws_instance.estacao_lan.private_ip
}

output "como_acessar_estacao" {
  value = "Console AWS -> EC2 -> estacao-lan -> Connect -> Session Manager. Depois: sudo -i; cd /opt/lab-g7/attack; sudo ./run_attack.sh"
}

output "mapa_ips" {
  value = {
    gateway     = "${var.ips.gw_wan} / ${var.ips.gw_dmz} / ${var.ips.gw_lan}"
    web_dmz     = var.ips.web_dmz
    estacao_lan = var.ips.estacao_lan
    wazuh       = var.enable_wazuh ? var.ips.wazuh : "desabilitado"
    resolver    = var.authorized_resolver
  }
}
