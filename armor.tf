# These resources illustrate the reference root. The staged infrastructure
# separately creates service identities, API access and its Vertex AI floor.
variable "protect" { default = false }
locals {
  location_path = "projects/${var.project_id}/locations/${var.region}"
  directions    = var.protect ? toset(["request", "response"]) : toset([])
}
resource "google_data_loss_prevention_inspect_template" "identifier" {
  count       = var.protect ? 1 : 0
  parent      = local.location_path
  template_id = "agw-ssn-inspect-template"
  inspect_config {
    info_types { name = "US_SOCIAL_SECURITY_NUMBER" }
    min_likelihood = "POSSIBLE"
  }
}
resource "google_data_loss_prevention_deidentify_template" "replacement" {
  count       = var.protect ? 1 : 0
  parent      = local.location_path
  template_id = "agw-ssn-redaction-template"
  deidentify_config {
    info_type_transformations {
      transformations {
        info_types { name = "US_SOCIAL_SECURITY_NUMBER" }
        primitive_transformation {
          replace_with_info_type_config = true
        }
      }
    }
  }
}
resource "google_model_armor_template" "inline" {
  for_each    = local.directions
  project     = var.project_id
  location    = var.region
  template_id = "agw-${each.key}-template"
  filter_config {
    pi_and_jailbreak_filter_settings {
      filter_enforcement = "ENABLED"
      confidence_level   = "MEDIUM_AND_ABOVE"
    }
    sdp_settings {
      advanced_config {
        inspect_template    = google_data_loss_prevention_inspect_template.identifier[0].id
        deidentify_template = google_data_loss_prevention_deidentify_template.replacement[0].id
      }
    }
  }
}
resource "google_network_services_authz_extension" "content" {
  count     = var.protect ? 1 : 0
  provider  = google-beta
  project   = var.project_id
  name      = "${var.gateway_name}-ma-authz"
  location  = var.region
  timeout   = "3s"
  fail_open = false
  service   = "modelarmor.${var.region}.rep.googleapis.com"
  metadata = {
    model_armor_settings = jsonencode([{
      request_template_id  = google_model_armor_template.inline["request"].id
      response_template_id = google_model_armor_template.inline["response"].id
    }])
  }
}
resource "google_network_security_authz_policy" "content" {
  count          = var.protect ? 1 : 0
  provider       = google-beta
  project        = var.project_id
  name           = "${var.gateway_name}-ma-policy"
  location       = var.region
  action         = "CUSTOM"
  policy_profile = "CONTENT_AUTHZ"
  target {
    resources = [google_network_services_agent_gateway.edge.id]
  }
  custom_provider {
    authz_extension {
      resources = [google_network_services_authz_extension.content[0].id]
    }
  }
}
