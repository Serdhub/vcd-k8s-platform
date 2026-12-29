# =====================================================================
# Application Port Profiles
#  - Data sources for system profiles (SYSTEM scope)
#  - Custom tenant profiles for Postgres, NodePorts, K8s API and ops UI
# =====================================================================
data "vcd_nsxt_app_port_profile" "ssh" {
  scope = "SYSTEM"
  name  = "SSH"
}

data "vcd_nsxt_app_port_profile" "http" {
  scope = "SYSTEM"
  name  = "HTTP"
}

data "vcd_nsxt_app_port_profile" "https" {
  scope = "SYSTEM"
  name  = "HTTPS"
}

data "vcd_nsxt_app_port_profile" "dns" {
  scope = "SYSTEM"
  name  = "DNS"
}

data "vcd_nsxt_app_port_profile" "ntp" {
  scope = "SYSTEM"
  name  = "NTP"
}

# PostgreSQL 5432
resource "vcd_nsxt_app_port_profile" "pg_admin" {
  org             = data.vcd_org_vdc.vdc.org
  edge_gateway_id = data.vcd_nsxt_edgegateway.edge.id
  name            = "app-postgres"

  port {
    protocol = "TCP"
    ports    = ["5432"]
  }
}

# Kubernetes NodePorts 30000-32767
resource "vcd_nsxt_app_port_profile" "nodeports" {
  org             = data.vcd_org_vdc.vdc.org
  edge_gateway_id = data.vcd_nsxt_edgegateway.edge.id
  name            = "app-k8s-nodeports"

  port {
    protocol = "TCP"
    ports    = ["30000-32767"]
  }
}

# Kubernetes API server 6443
resource "vcd_nsxt_app_port_profile" "k8s_api" {
  org             = data.vcd_org_vdc.vdc.org
  edge_gateway_id = data.vcd_nsxt_edgegateway.edge.id
  name            = "app-k8s-api"

  port {
    protocol = "TCP"
    ports    = ["6443"]
  }
}

# Ops UIs: Grafana 3000 and Kibana 5601
resource "vcd_nsxt_app_port_profile" "ops_ui" {
  org             = data.vcd_org_vdc.vdc.org
  edge_gateway_id = data.vcd_nsxt_edgegateway.edge.id
  name            = "app-ops-ui"

  port {
    protocol = "TCP"
    ports    = ["3000", "5601"]
  }
}
