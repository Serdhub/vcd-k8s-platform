# =====================================================================
# NSX-T firewall on the edge gateway
# Principles: implicit default deny (final DROP rule), east-west traffic
# between internal subnets allowed, ingress only for the intended
# services and sources, egress HTTPS/DNS/NTP for patches and images.
# =====================================================================
resource "vcd_nsxt_firewall" "edge_fw" {
  edge_gateway_id = data.vcd_nsxt_edgegateway.edge.id

  # --- Inbound from the outside --------------------------------------
  # SSH to the bastion (DNAT port 2222) only from admin IPs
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

  # HTTP/HTTPS to HAProxy (DNAT 80/443)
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

  # Grafana, Kibana and GitLab exposed only to admin IPs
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

    # 3000 (Grafana), 5601 (Kibana) and 443 (GitLab), post-DNAT ports
    app_port_profile_ids = [
      vcd_nsxt_app_port_profile.ops_ui.id,
      data.vcd_nsxt_app_port_profile.https.id,
    ]
  }

  # --- East-west traffic between tenant subnets -----------------------
  # K8s nodes talk to the API server, DHCP and each other; services
  # (monitoring/logging/db) are reachable from the nodes.
  rule {
    name        = "allow-internal-east-west"
    action      = "ALLOW"
    direction   = "IN_OUT"
    ip_protocol = "IPV4"

    source { security_groups = [vcd_nsxt_security_group.internal.id] }
    destination { security_groups = [vcd_nsxt_security_group.internal.id] }
  }

  # Cluster NodePorts reachable from HAProxy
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

  # Kubernetes API server (6443) from the bastion and the services net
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

  # PostgreSQL: only from K8s nodes and the bastion
  rule {
    name        = "allow-k8s-to-postgres"
    action      = "ALLOW"
    direction   = "IN_OUT"
    ip_protocol = "IPV4"

    source {
      ip_sets      = [for ips in vcd_nsxt_ip_set.k8s_nets : ips.id]
      ip_addresses = [var.vm_ips["bastion"]]
    }
    destination { ip_addresses = [var.vm_ips["database"]] }

    app_port_profile_ids = [vcd_nsxt_app_port_profile.pg_admin.id]
  }

  # --- Egress to the Internet ------------------------------------------
  # HTTPS for OCI registries, apt, Catalog, CSE image downloads
  rule {
    name        = "allow-internal-egress-https"
    action      = "ALLOW"
    direction   = "OUT"
    ip_protocol = "IPV4"

    source { security_groups = [vcd_nsxt_security_group.internal.id] }
    destination { ip_addresses = ["any"] }

    app_port_profile_ids = [data.vcd_nsxt_app_port_profile.https.id]
  }

  # Outbound DNS and NTP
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

  # HTTP required by apt (or configure HTTPS-only mirrors)
  rule {
    name        = "allow-internal-egress-http-apt"
    action      = "ALLOW"
    direction   = "OUT"
    ip_protocol = "IPV4"

    source { security_groups = [vcd_nsxt_security_group.internal.id] }
    destination { ip_addresses = ["any"] }

    app_port_profile_ids = [data.vcd_nsxt_app_port_profile.http.id]
  }

  # --- Default deny (last edge gateway rule) ---------------------------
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
