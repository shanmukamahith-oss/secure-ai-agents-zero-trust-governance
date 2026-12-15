variable "enforce" { default = false }
resource "google_network_services_authz_extension" "identity" {
  name            = "${var.gateway_name}-iap-ext"
  location        = var.region
  project         = var.project_id
  service         = "iap.googleapis.com"
  fail_open       = false
  timeout         = "3s"
  forward_headers = ["Authorization", "X-Goog-User-Project"]
  metadata = merge({ iapPolicyVersion = "V1" }, var.enforce ? {} : { iamEnforcementMode = "DRY_RUN" })
}
resource "google_network_security_authz_policy" "identity" {
  provider       = google-beta
  name           = "${var.gateway_name}-iap-policy"
  project        = var.project_id
  location       = var.region
  action         = "CUSTOM"
  policy_profile = "REQUEST_AUTHZ"
  target {
    resources = [google_network_services_agent_gateway.edge.id]
  }
  custom_provider {
    authz_extension {
      resources = [google_network_services_authz_extension.identity.id]
    }
  }
}
