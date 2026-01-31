variable "f2_availability_zone" {
  description = "Availability zone"
  type        = string
  default     = "ru-central1-b"
}

variable "f2_sa_name" {
  description = "Service account name"
  type        = string
  default     = "terraform"
}

variable "f2_folder_id" {
  description = "Project folder id"
  type        = string
  default     = "b1g3q0n3s04dfef5gsq2"
}

variable "f2_network_name" {
  description = "Name of the VPC network for Future 2.0"
  type        = string
  default     = "future2-vpc"
}

variable "f2_subnet_name" {
  description = "Name of the public subnet"
  type        = string
  default     = "future2-public-subnet"
}

variable "f2_subnet_cidr" {
  description = "IPv4 CIDR blocks for the public subnet"
  type        = list(string)
  default     = ["10.10.0.0/24"]
}

variable "f2_vm_name" {
  description = "Future 2.0 VM name"
  type        = string
  default     = "future2-platform-dev"
}

variable "f2_vm_image_name" {
  description = "Future 2.0 VM base image"
  type        = string
  default     = "ubuntu-2204-lts"
}

variable "f2_vm_cores" {
  description = "Future 2.0 VM vCPUs"
  type        = number
  default     = 4
}

variable "f2_vm_ram_gb" {
  description = "Future 2.0 VM RAM in GB"
  type        = number
  default     = 16
}

variable "f2_vm_disk_size_gb" {
  description = "Boot disk size in GB"
  type        = number
  default     = 100
}

variable "f2_metadata" {
  description = "Future 2.0 VM meta"
  type        = string
  default     = "~/yc/future2/metadata.yml"
}
