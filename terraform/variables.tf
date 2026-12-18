variable "bucket_name" {
  description = "Name for site bucket"
  type        = string
}

variable "github_repo" {
  description = "GitHub repo allowed to deploy, as owner/name"
  type        = string
  default     = "QuezIsCoding/monthly-budget"
}