variable "cloud_id" { type = string }
variable "folder_id" { type = string }
variable "zone" {
  type    = string
  default = "ru-central1-a"
}

variable "ssh_public_keys" {
  type        = list(string)
  description = <<-EOT
    Публичные SSH-ключи студентов: по одному ключу на каждый стенд.
    Длина списка задаёт число стендов: ключ с номером N (с единицы) попадает
    на обе ВМ стенда netlab-N и больше ни на какие другие.
    Для демонстрации на одном стенде достаточно списка из одного ключа.
  EOT

  validation {
    condition     = length(var.ssh_public_keys) > 0 && length(distinct(var.ssh_public_keys)) == length(var.ssh_public_keys)
    error_message = "Нужен хотя бы один ключ, и ключи не должны повторяться: один ключ — один стенд."
  }
}

variable "teacher_ssh_public_key" {
  type        = string
  default     = ""
  description = "Публичный ключ преподавателя (пользователь teacher) для проверки стендов. Пусто — не добавлять."
}

variable "allowed_ssh_cidr" {
  type        = list(string)
  description = "Адреса, с которых разрешён SSH (сеть вуза)"
}

variable "rule_applied_stands" {
  type        = list(number)
  default     = []
  description = <<-EOT
    Номера стендов (с единицы), на которых преподаватель уже применил правило
    студента: открыт TCP 8080 в приватный сегмент из группы безопасности bastion.
    По умолчанию пусто: на всех стендах базовое состояние (закрыто всё, кроме SSH).
    Студенту права на изменение группы безопасности не выдаются.
  EOT
}
