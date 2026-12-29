# =====================================================================
# Output: kubeconfig dei cluster, stato e endpoint pubblici
# =====================================================================
output "kubernetes_versions" {
  description = "Versione Kubernetes dei cluster creati"
  value = {
    for k, c in vcd_cse_kubernetes_cluster.k8s : k => c.kubernetes_version
  }
}

output "cluster_states" {
  description = "Stato dei cluster (provisioned = pronto)"
  value = {
    for k, c in vcd_cse_kubernetes_cluster.k8s : k => c.state
  }
}

output "kubeconfig" {
  description = "Kubeconfig di ogni cluster (salvare in modo sicuro)"
  value = {
    for k, c in vcd_cse_kubernetes_cluster.k8s : k => c.kubeconfig
  }
  sensitive = true
}

output "vm_ips" {
  description = "IP delle VM di servizio"
  value = {
    for k, vm in module.service_vm : k => vm.ip
  }
}

output "public_endpoints" {
  description = "Endpoint esposti sull'edge gateway"
  value = {
    ssh_bastion = "${var.edge_public_ip}:${var.external_ports["ssh_bastion"]}"
    web         = "http://${var.edge_public_ip}/"
    https       = "https://${var.edge_public_ip}/"
    grafana     = "http://${var.edge_public_ip}:${var.external_ports["grafana"]}"
    kibana      = "http://${var.edge_public_ip}:${var.external_ports["kibana"]}"
    gitlab      = "https://${var.edge_public_ip}:${var.external_ports["gitlab"]}"
  }
}

output "cluster_networks" {
  description = "Reti e CIDR assegnati ai cluster"
  value = {
    for k, net in vcd_network_routed_v2.k8s : k => {
      network = net.name
      cidr    = var.clusters[k].network_cidr
    }
  }
}
