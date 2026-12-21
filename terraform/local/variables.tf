variable "name" {
  description = "Name of the virtual machine and prefix of its disks"
  type        = string
  default     = "flea-market-server"
}

variable "vcpu" {
  description = "Number of virtual CPUs"
  type        = number
  default     = 4
}

variable "memory_mib" {
  description = "Memory in MiB"
  type        = number
  default     = 6144
}

variable "disk_gib" {
  description = "Size of the system disk in GiB"
  type        = number
  default     = 30
}

variable "ip_address" {
  description = "Static address in the libvirt default network (192.168.122.0/24)"
  type        = string
  default     = "192.168.122.50"
}

variable "ssh_user" {
  description = "Administrative user created on the server"
  type        = string
  default     = "ops"
}

variable "ssh_public_key_path" {
  description = "Public key allowed to log in as ssh_user"
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "base_image_url" {
  description = "Cloud image the server is created from"
  type        = string
  default     = "https://cloud-images.ubuntu.com/resolute/current/resolute-server-cloudimg-amd64.img"
}
