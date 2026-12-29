# =====================================================================
# Firewall NSX-T sull'edge gateway
# Princìpi: default deny implicito (ultima regola DROP), traffico
# interno tra subnet consentito, ingress solo sui servizi voluti e
# solo dalle sorgenti ammesse, egress HTTPS/DNS/NTP per patch e immagini.
# =====================================================================
resource "vcd_nsxt_firewall" "edge_fw" {
  edge_gateway_id = data.vcd_nsxt_edgegateway.edge.id

  # --- Ingress dal mondo esterno -------------------------------------
  # SSH sul bastion (DNAT porta 2222) solo dagli IP amministrativi
  rule {
    name        = "allow-admin-ssh-to-bastion"
    action      = "ALLOW"
    direction   = "IN"
    ip_protocol = "IPV4"

    source { ip_sets = [vcd_nsxt_ip_set.admin.id] }
    destination { ip_addresses = [var.vm_ips["bastion"]] }

    app_port_profile_ids = [
      data.vcd_nsxt_app_port_profile.ssh.id,
    ]
  }

  # HTTP/HTTPS verso HAProxy (DNAT 80/443)
  rule {
    name        = "allow-web-to-haproxy"
    action      = "ALLOW"
    direction   = "IN"
    ip_protocol = "IPV4"

    source { ip_addresses = ["any"] }
    destination { ip_addresses = [var.vm_ips["haproxy"]] }

    app_port_profile_ids = [
      data.vcd_nsxt_app_port_profile.http.id,
      data.vcd_nsxt_app_port_profile.https.id,
    ]
  }

  # Grafana, Kibana e GitLab esposti solo agli IP amministrativi
  rule {
    name        = "allow-admin-to-ops-ui"
    action      = "ALLOW"
    direction   = "IN"
    ip_protocol = "IPV4"

    source { ip_sets = [vcd_nsxt_ip_set.admin.id] }
    destination {
      ip_addresses = [
        var.vm_ips["monitoring"],
        var.vm_ips["logging"],
        var.vm_ips["cicd"],
      ]
    }

    # 3000 (Grafana), 5601 (Kibana) e 443 (GitLab), porte interne post-DNAT
    app_port_profile_ids = [
      vcd_nsxt_app_port_profile.ops_ui.id,
      data.vcd_nsxt_app_port_profile.https.id,
    ]
  }

  # --- Traffico interno tra le subnet del tenant ----------------------
  # I nodi K8s parlano con API server, DHCP e tra loro; i servizi
  # (monitoring/logging/db) sono raggiungibili dai nodi.
  rule {
    name        = "allow-internal-east-west"
    action      = "ALLOW"
    direction   = "IN_OUT"
    ip_protocol = "IPV4"

    source { security_groups = [vcd_nsxt_security_group.internal.id] }
    destination { security_groups = [vcd_nsxt_security_group.internal.id] }
  }

  # Porte NodePort dei cluster raggiungibili da HAProxy
  rule {
    name        = "allow-haproxy-to-k8s-nodeports"
    action      = "ALLOW"
    direction   = "IN_OUT"
    ip_protocol = "IPV4"

    source { ip_addresses = [var.vm_ips["haproxy"]] }
    destination {
      ip_sets = [for ips in vcd_nsxt_ip_set.k8s_nets : ips.id]
    }

    app_port_profile_ids = [vcd_nsxt_app_port_profile.nodeports.id]
  }

  # API server Kubernetes (6443) dal bastion e dalla rete servizi
  rule {
    name        = "allow-services-to-k8s-api"
    action      = "ALLOW"
    direction   = "IN_OUT"
    ip_protocol = "IPV4"

    source { ip_sets = [vcd_nsxt_ip_set.services_net.id] }
    destination {
      ip_sets = [for ips in vcd_nsxt_ip_set.k8s_nets : ips.id]
    }

    app_port_profile_ids = [vcd_nsxt_app_port_profile.k8s_api.id]
  }

  # PostgreSQL: solo dai nodi K8s e dal bastion
  rule {
    name        = "allow-k8s-to-postgres"
    action      = "ALLOW"
    direction   = "IN_OUT"
    ip_protocol = "IPV4"

    source {
      ip_sets   = [for ips in vcd_nsxt_ip_set.k8s_nets : ips.id]
      ip_addresses = [var.vm_ips["bastion"]]
    }
    destination { ip_addresses = [var.vm_ips["database"]] }

    app_port_profile_ids = [vcd_nsxt_app_port_profile.pg_admin.id]
  }

  # --- Egress verso Internet ------------------------------------------
  # HTTPS per registry OCI, apt, Catalog, download di immagini CSE
  rule {
    name        = "allow-internal-egress-https"
    action      = "ALLOW"
    direction   = "OUT"
    ip_protocol = "IPV4"

    source { security_groups = [vcd_nsxt_security_group.internal.id] }
    destination { ip_addresses = ["any"] }

    app_port_profile_ids = [data.vcd_nsxt_app_port_profile.https.id]
  }

  # DNS e NTP in uscita
  rule {
    name        = "allow-internal-egress-dns-ntp"
    action      = "ALLOW"
    direction   = "OUT"
    ip_protocol = "IPV4"

    source { security_groups = [vcd_nsxt_security_group.internal.id] }
    destination { ip_addresses = ["any"] }

    app_port_profile_ids = [
      data.vcd_nsxt_app_port_profile.dns.id,
      data.vcd_nsxt_app_port_profile.ntp.id,
    ]
  }

  # HTTP necessario ad apt (o configurare solo mirror HTTPS)
  rule {
    name        = "allow-internal-egress-http-apt"
    action      = "ALLOW"
    direction   = "OUT"
    ip_protocol = "IPV4"

    source { security_groups = [vcd_nsxt_security_group.internal.id] }
    destination { ip_addresses = ["any"] }

    app_port_profile_ids = [data.vcd_nsxt_app_port_profile.http.id]
  }

  # --- Default deny (ultima regola dell'edge gateway) ------------------
  rule {
    name        = "default-deny"
    action      = "DROP"
    direction   = "IN_OUT"
    ip_protocol = "IPV4"

    source { ip_addresses = ["any"] }
    destination { ip_addresses = ["any"] }

    logging_enabled = true
  }
}
