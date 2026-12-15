variable "aws_region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "us-east-1"
}

variable "app_name" {
  description = "Name used for the server, firewall rules and tags."
  type        = string
  default     = "memos"
}

variable "image" {
  description = "Full Docker image reference to run, e.g. someuser/memos:<commit sha>."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9._/-]*:[A-Za-z0-9._-]+$", var.image))
    error_message = "image must look like name:tag, with an explicit tag."
  }
}

variable "instance_type" {
  description = "EC2 instance size."
  type        = string
  default     = "t3.micro"
}
