variable "prefix" {
  type = string
}

variable "aws_region" {
  type = string
}

variable "asg_name" {
  type = string
}

variable "alb_arn_suffix" {
  type = string
}

variable "tg_arn_suffix" {
  type = string
}

variable "cpu_target" {
  type = number
}

variable "capacidad_minima" {
  type = number
}

variable "tags" {
  type = map(string)
}
