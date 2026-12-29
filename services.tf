# =====================================================================
# "platform-services" vApp and service VMs:
# bastion, haproxy, monitoring, database (PostgreSQL), logging
# (OpenSearch) and CI/CD (GitLab CE)
# =====================================================================
locals {
  service_user_data = {
    bastion = templatefile("${path.module}/cloud-init/bastion.yaml.tftpl", {
      ssh_public_key = var.ssh_public_key
    })
    haproxy = templatefile("${path.module}/cloud-init/haproxy.yaml.tftpl", {
      ssh_public_key     = var.ssh_public_key
      dev_ingress_nodes  = join(",", [for ip in var.k8s_ingress_nodes["dev"] : "${ip}:30080"])
      dev_ingress_tls    = join(",", [for ip in var.k8s_ingress_nodes["dev"] : "${ip}:30443"])
      prod_ingress_nodes = join(",", [for ip in var.k8s_ingress_nodes["prod"] : "${ip}:30080"])
      prod_ingress_tls   = join(",", [for ip in var.k8s_ingress_nodes["prod"] : "${ip}:30443"])
    })
    monitoring = templatefile("${path.module}/cloud-init/monitoring.yaml.tftpl", {
      ssh_public_key   = var.ssh_public_key
      grafana_password = var.grafana_admin_password
    })
    database = templatefile("${path.module}/cloud-init/database.yaml.tftpl", {
      ssh_public_key = var.ssh_public_key
      db_password    = var.db_admin_password
    })
    logging = templatefile("${path.module}/cloud-init/logging.yaml.tftpl", {
      ssh_public_key = var.ssh_public_key
      os_password    = var.opensearch_initial_password
    })
    cicd = templatefile("${path.module}/cloud-init/cicd.yaml.tftpl", {
      ssh_public_key  = var.ssh_public_key
      gitlab_password = var.gitlab_root_password
    })
  }
}

resource "vcd_vapp" "services" {
  org  = var.org_name
  vdc  = var.vdc_name
  name = "platform-services"
}

module "service_vm" {
  source   = "./modules/linux-vm"
  for_each = local.service_user_data

  org_name     = var.org_name
  vdc_name     = var.vdc_name
  vapp_id      = vcd_vapp.services.id
  network_name = vcd_network_routed_v2.services.name

  vm_name       = each.key
  computer_name = "svc-${each.key}"
  ip            = var.vm_ips[each.key]

  catalog_name  = var.vm_catalog_name
  template_name = var.vm_template_name

  cpu          = var.vm_sizing[each.key].cpu
  memory_mb    = var.vm_sizing[each.key].mem
  disk_size_gb = var.vm_sizing[each.key].disk

  ssh_public_key = var.ssh_public_key
  user_data      = each.value
}
