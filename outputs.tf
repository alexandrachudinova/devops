output "bastion_ips" {
  value = yandex_compute_instance.bastion[*].network_interface[0].nat_ip_address
}
output "app_private_ips" {
  value = yandex_compute_instance.app[*].network_interface[0].ip_address
}
