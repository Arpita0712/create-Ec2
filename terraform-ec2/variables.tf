variable "project_name" {
  description = "Unique project name, used for AWS resources and generated files"
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]([-a-z0-9]{0,38}[a-z0-9])?$", var.project_name))
    error_message = "Use 1 to 40 lowercase letters, digits or hyphens; start and end with a letter or digit."
  }
}

variable "my_ip" {
  description = "Your public IPv4 address in CIDR notation (for example, 203.0.113.10/32)"
  type        = string

  validation {
    condition     = can(cidrnetmask(var.my_ip)) && endswith(var.my_ip, "/32")
    error_message = "Provide a single public IPv4 address in CIDR notation, ending in /32."
  }
}

variable "aws_region" {
  description = "The AWS region to deploy resources in"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.medium"
}

variable "root_volume_size" {
  description = "Root volume size in GiB"
  type        = number
  default     = 30

  validation {
    condition     = var.root_volume_size >= 8 && floor(var.root_volume_size) == var.root_volume_size
    error_message = "Root volume size must be a whole number of at least 8 GiB."
  }
}

variable "additional_ingress_rules" {
  description = "Optional TCP ingress rules; no application ports are open by default"
  type = list(object({
    port        = number
    cidr        = string
    description = string
  }))
  default = []

  validation {
    condition = alltrue([
      for rule in var.additional_ingress_rules :
      rule.port >= 1 && rule.port <= 65535 && floor(rule.port) == rule.port && can(cidrnetmask(rule.cidr))
    ])
    error_message = "Each rule must have a TCP port from 1 to 65535 and a valid IPv4 CIDR."
  }
}