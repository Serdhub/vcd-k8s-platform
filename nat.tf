# =====================================================================
# NAT on the NSX-T edge gateway
#  - SNAT for the three subnets (egress to the Internet/external nets)
#  - DNAT for exposed services: bastion SSH, web (HAProxy), ops UIs
# =====================================================================

# ---- SNAT ------------------------------------------------------------
resource "vcd_nsxt_nat_rule" "snat" {
  for_each = var.clusters

  edge_gateway_id  = data.vcd_nsxt_edgegateway.edge.id
  name             = "snat-k8s-${each.key}"
  rule_type        = "SNAT"
  external_address = var.edge_public_ip
  internal_address = each.value.network_cidr
}

resource "vcd_nsxt_nat_rule" "snat_services" {
  edge_gateway_id  = data.vcd_nsxt_edgegateway.edge.id
  name             = "snat-services"
  rule_type        = "SNAT"
  external_address = var.edge_public_ip
  internal_address = var.services_network_cidr
}

# ---- DNAT ------------------------------------------------------------
# SSH -> bastion (external port 2222)
resource "vcd_nsxt_nat_rule" "dnat_bastion_ssh" {
  edge_gateway_id    = data.vcd_nsxt_edgegateway.edge.id
  name               = "dnat-bastion-ssh"
  rule_type          = "DNAT"
  external_address   = var.edge_public_ip
  internal_address   = var.vm_ips["bastion"]
  dnat_external_port = tostring(var.external_ports["ssh_bastion"])
  dnat_internal_port = "22"

  app_port_profile_id = data.vcd_nsxt_app_port_profile.ssh.id
}

# HTTP 80 -> HAProxy
resource "vcd_nsxt_nat_rule" "dnat_http" {
  edge_gateway_id    = data.vcd_nsxt_edgegateway.edge.id
  name               = "dnat-http"
  rule_type          = "DNAT"
  external_address   = var.edge_public_ip
  internal_address   = var.vm_ips["haproxy"]
  dnat_external_port = tostring(var.external_ports["http"])
  dnat_internal_port = tostring(var.external_ports["http"])

  app_port_profile_id = data.vcd_nsxt_app_port_profile.http.id
}

# HTTPS 443 -> HAProxy
resource "vcd_nsxt_nat_rule" "dnat_https" {
  edge_gateway_id    = data.vcd_nsxt_edgegateway.edge.id
  name               = "dnat-https"
  rule_type          = "DNAT"
  external_address   = var.edge_public_ip
  internal_address   = var.vm_ips["haproxy"]
  dnat_external_port = tostring(var.external_ports["https"])
  dnat_internal_port = tostring(var.external_ports["https"])

  app_port_profile_id = data.vcd_nsxt_app_port_profile.https.id
}

# Ops UIs (Grafana / Kibana / GitLab), admins only
resource "vcd_nsxt_nat_rule" "dnat_ops_ui" {
  for_each = {
    grafana = {
      ext_port = "8443"
      vm       = "monitoring"
      in_port  = "3000"
    }
    kibana = {
      ext_port = "8444"
      vm       = "logging"
      in_port  = "5601"
    }
    gitlab = {
      ext_port = "8445"
      vm       = "cicd"
      in_port  = "443"
    }
  }

  edge_gateway_id    = data.vcd_nsxt_edgegateway.edge.id
  name               = "dnat-${each.key}"
  rule_type          = "DNAT"
  external_address   = var.edge_public_ip
  internal_address   = var.vm_ips[each.value.vm]
  dnat_external_port = each.value.ext_port
  dnat_internal_port = each.value.in_port
  # Return traffic for the DNAT uses the generic HTTPS profile
  # (the internal port is selected by dnat_internal_port)

  app_port_profile_id = data.vcd_nsxt_app_port_profile.https.id
}
