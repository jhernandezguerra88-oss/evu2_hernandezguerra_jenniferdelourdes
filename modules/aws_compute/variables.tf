variable "prefix" {
  type = string
}

variable "asg_name" {
  description = "Nombre estable del ASG (entrada del bootstrap; evita ciclos con el Launch Template)"
  type        = string
}

variable "ec2_name" {
  description = "Valor de la etiqueta Name de las instancias"
  type        = string
}

variable "policy_name" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "subnet_ids" {
  type = list(string)
}

variable "alb_sg_id" {
  type = string
}

variable "instance_sg_id" {
  type = string
}

variable "instance_type" {
  type = string
}

variable "instance_profile_name" {
  type = string
}

variable "user_data" {
  type = string
}

variable "crear_asg" {
  type = bool
}

variable "token_presente" {
  description = "true si operator.json existe en el prefijo de control (se comprueba sin leer su contenido)"
  type        = bool
}

variable "capacidad_inicial" {
  type = number
}

variable "capacidad_minima" {
  type = number
}

variable "capacidad_maxima" {
  type = number
}

variable "cpu_target" {
  type = number
}

variable "warmup_seconds" {
  type = number
}

variable "health_grace_seconds" {
  type = number
}

variable "sesion_persistente_segundos" {
  description = "Duracion de la cookie de persistencia del ALB (s)"
  type        = number
}

variable "mantenimiento_min_sano" {
  description = "Porcentaje minimo sano durante reemplazos (instance_maintenance_policy)"
  type        = number
}

variable "mantenimiento_max_sano" {
  description = "Porcentaje maximo sano durante reemplazos (instance_maintenance_policy)"
  type        = number
}

variable "tags" {
  type = map(string)
}
