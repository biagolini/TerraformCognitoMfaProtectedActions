# ============================================================================
# Locals
# ============================================================================

locals {
  frontend_url          = "http://${aws_s3_bucket_website_configuration.frontend.website_endpoint}"
  frontend_url_callback = "${local.frontend_url}/callback"
}
