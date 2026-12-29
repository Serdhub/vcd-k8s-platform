# =====================================================================
# Due cluster Kubernetes (CSE / TKGm) gestiti nativamente dal provider
# VMware Cloud Director >= 3.14.1 con CSE 4.2.x
#
# NOTA: api_token_file deve puntare a un file di API token generato con
# vcd_api_token per un utente del tenant con ruolo "Kubernetes Cluster
# Author". Per CSE 4.2.2+ NON usare il token dell'admin di sistema.
# =====================================================================
locals {
  # CIDR pods/services distinti per i due cluster (niente sovrapposizioni)
  cluster_cidrs = {
    dev = {
      pods     = "100.96.0.0/12"
      services = "100.64.0.0/14"
    }
    prod = {
      pods     = "100.112.0.0/12"
      services = "100.68.0.0/14"
    }
  }
}

data "vcd_vm_sizing_policy" "sizes" {
  for_each = toset(distinct(concat(
    [for c in var.clusters : c.control_plane_size],
    [for c in var.clusters : c.worker_sizing],
  )))

  name = each.value
}

resource "vcd_cse_kubernetes_cluster" "k8s" {
  for_each = var.clusters

  cse_version = var.cse_version
  name        = "k8s-${each.key}"

  org    = data.vcd_org_vdc.vdc.org
  vdc_id = data.vcd_org_vdc.vdc.id

  network_id             = vcd_network_routed_v2.k8s[each.key].id
  kubernetes_template_id = data.vcd_catalog_vapp_template.k8s_ova.id

  api_token_file = var.api_token_file
  ssh_public_key = var.ssh_public_key

  pods_cidr     = local.cluster_cidrs[each.key].pods
  services_cidr = local.cluster_cidrs[each.key].services

  control_plane {
    machine_count      = each.value.cp_count
    disk_size_gi       = 20
    sizing_policy_id   = data.vcd_vm_sizing_policy.sizes[each.value.control_plane_size].id
    storage_profile_id = data.vcd_storage_profile.sp.id
  }

  worker_pool {
    name               = "pool-1"
    machine_count      = each.value.worker_count
    disk_size_gi       = 20
    sizing_policy_id   = data.vcd_vm_sizing_policy.sizes[each.value.worker_sizing].id
    storage_profile_id = data.vcd_storage_profile.sp.id
  }

  default_storage_class {
    name               = "default-sc"
    storage_profile_id = data.vcd_storage_profile.sp.id
    reclaim_policy     = "delete"
    filesystem         = "ext4"
  }

  auto_repair_on_errors      = true
  node_health_check          = true
  operations_timeout_minutes = 120

  depends_on = [vcd_nsxt_network_dhcp.k8s_dhcp]
}
