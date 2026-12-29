# =====================================================================
# Outputs: cluster kubeconfigs, state and public endpoints
# =====================================================================
output "kubernetes_versions" {
  description = "Kubernetes version of the created clusters"
  value = {
    for k, c in vcd_cse_kubernetes_cluster.k8s : k => c.kubernetes_version
  }
}

output "cluster_states" {
  description = "Cluster states (provisioned = ready)"
  value = {
    for k, c in vcd_cse_kubernetes_cluster.k8s : k => c.state
  }
}

output "kubeconfig" {
  description = "Kubeconfig of each cluster (store securely)"
  value = {
    for k, c in vcd_cse_kubernetes_cluster.k8s : k => c.kubeconfig
  }
  sensitive = true
}

output "vm_ips" {
  description = "IPs of the service VMs"
  value = {
    for k, vm in module.service_vm : k => vm.ip
  }
}

output "public_endpoints" {
  description = "Endpoints exposed on the edge gateway"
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
  description = "Networks and CIDRs assigned to the clusters"
  value = {
    for k, net in vcd_network_routed_v2.k8s : k => {
      network = net.name
      cidr    = var.clusters[k].network_cidr
    }
  }
}
