output "vm_image_id" {
  description = "Future 2.0 dev vm image id"
  value = data.yandex_compute_image.this.id
}

output "subnet_id" {
  description = "Future 2.0 dev public vm subnet id"
  value       = yandex_vpc_subnet.this.id
}

output "network_id" {
  description = "Future 2.0 dev VPC network id"
  value       = yandex_vpc_network.this.id
}

output "vm_name" {
  description = "Future 2.0 dev vm name"
  value       = yandex_compute_instance.this.name
}

output "vm_external_ip_address" {
  description = "Future 2.0 dev vm public ip"
  value       = yandex_compute_instance.this.network_interface[0].nat_ip_address
}

output "vm_internal_ip_address" {
  description = "Future 2.0 dev vm internal ip"
  value       = yandex_compute_instance.this.network_interface[0].ip_address
}