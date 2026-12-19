variable "bucket_name" {
  description = "Name for site bucket"
  type        = string
}

variable "github_repo_subject" {
  description = "GitHub repo identity as it appears in the OIDC token subject (owner@id/repo@id)"
  type        = string
  default     = "QuezIsCoding@157976108/monthly-budget@1496843021"
}