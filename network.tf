# =====================================================================
# Data sources: VDC, rete esterna, edge gateway, cataloghi e policy CSE
# =====================================================================
data "vcd_org_vdc" "vdc" {
  org  = var.org_name
  name = var.vdc_name
}

data "vcd_external_network_v2" "ext_net" {
  name = var.external_network_name
}

data "vcd_nsxt_edgegateway" "edge" {
  org      = data.vcd_org_vdc.vdc.org
  owner_id = data.vcd_org_vdc.vdc.id
  name     = var.edge_gateway_name
}

data "vcd_catalog" "tkg" {
  org  = var.tkg_catalog_org
  name = var.tkg_catalog_name
}

data "vcd_catalog_vapp_template" "k8s_ova" {
  org        = data.vcd_catalog.tkg.org
  catalog_id = data.vcd_catalog.tkg.id
  name       = var.kubernetes_template_name
}

data "vcd_vm_sizing_policy" "default" {
  name = var.sizing_policy_name
}

data "vcd_storage_profile" "sp" {
  org  = data.vcd_org_vdc.vdc.org
  vdc  = data.vcd_org_vdc.vdc.name
  name = var.storage_profile_name
}

# =====================================================================
# Routed Org VDC networks (NSX-T) agganciate all'edge gateway
#  - net-services : bastion, haproxy, monitoring, db, logging, CI/CD
#  - net-k8s-dev  : cluster Kubernetes "dev"
#  - net-k8s-prod : cluster Kubernetes "prod"
# =====================================================================
resource "vcd_network_routed_v2" "services" {
  edge_gateway_id = data.vcd_nsxt_edgegateway.edge.id
  name            = "net-services"
  gateway         = cidrhost(var.services_network_cidr, 1)
  prefix_length   = 24

  static_ip_pool {
    start_address = cidrhost(var.services_network_cidr, 10)
    end_address   = cidrhost(var.services_network_cidr, 200)
  }
}

resource "vcd_network_routed_v2" "k8s" {
  for_each = var.clusters

  edge_gateway_id = data.vcd_nsxt_edgegateway.edge.id
  name            = "net-k8s-${each.key}"
  gateway         = cidrhost(each.value.network_cidr, 1)
  prefix_length   = 24

  static_ip_pool {
    start_address = cidrhost(each.value.network_cidr, 10)
    end_address   = cidrhost(each.value.network_cidr, 200)
  }
}

# DHCP obbligatorio sulle reti dei cluster CSE (i nodi TKG la richiedono)
resource "vcd_nsxt_network_dhcp" "k8s_dhcp" {
  for_each = var.clusters

  org               = data.vcd_org_vdc.vdc.org
  client_network_id = vcd_network_routed_v2.k8s[each.key].id

  pool {
    start_address = cidrhost(each.value.network_cidr, 10)
    end_address   = cidrhost(each.value.network_cidr, 100)
  }

  dhcp_server {
    mode = "EDGE"
  }
}

# =====================================================================
# NSX-T IP Sets e Security Group usati nelle regole di firewall
# =====================================================================
resource "vcd_nsxt_ip_set" "admin" {
  org      = data.vcd_org_vdc.vdc.org
  edge_gateway_id = data.vcd_nsxt_edgegateway.edge.id
  name     = "ipset-admin"
  ip_addresses = var.admin_cidrs
}

resource "vcd_nsxt_ip_set" "services_net" {
  org            = data.vcd_org_vdc.vdc.org
  edge_gateway_id = data.vcd_nsxt_edgegateway.edge.id
  name           = "ipset-services"
  ip_addresses   = [var.services_network_cidr]
}

resource "vcd_nsxt_ip_set" "k8s_nets" {
  for_each = var.clusters

  org            = data.vcd_org_vdc.vdc.org
  edge_gateway_id = data.vcd_nsxt_edgegateway.edge.id
  name           = "ipset-k8s-${each.key}"
  ip_addresses   = [each.value.network_cidr]
}

# Gruppo di tutte le subnet interne: usato per la regola di egress
resource "vcd_nsxt_security_group" "internal" {
  org             = data.vcd_org_vdc.vdc.org
  edge_gateway_id = data.vcd_nsxt_edgegateway.edge.id
  name            = "sg-internal-nets"

  members = concat(
    [vcd_nsxt_ip_set.services_net.id],
    [for ips in vcd_nsxt_ip_set.k8s_nets : ips.id],
  )
}

# Gli Application Port Profile sono definiti in app_port_profiles.tf
