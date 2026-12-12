variable "cloud_id"   { type = string }
variable "folder_id"  { type = string }
variable "zone" {
  type    = string
  default = "ru-central1-a"
}
variable "stand_count" {
  type        = number
  default     = 15
  description = "Число стендов (по одному на студента или пару)"
}
variable "allowed_ssh_cidr" {
  type        = list(string)
  description = "Адреса, с которых разрешён SSH (сеть вуза)"
}
variable "ssh_public_key" {
  type      = string
  sensitive = true
}
