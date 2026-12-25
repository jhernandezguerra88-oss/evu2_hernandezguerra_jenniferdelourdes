variable "aws_region" {
  description = "Region AWS autorizada"
  type        = string
  default     = "us-east-1"
}

variable "x" {
  description = "N.º de lista X (1 a 254), unico en el laboratorio"
  type        = number
  validation {
    condition     = var.x >= 1 && var.x <= 254
    error_message = "X debe estar entre 1 y 254."
  }
}

variable "curso" {
  description = "Curso con formato cNN (ej. c01)"
  type        = string
  validation {
    condition     = can(regex("^c[0-9]{2}$", var.curso))
    error_message = "El curso debe tener formato cNN."
  }
}

variable "build_ref" {
  description = "Referencia del build/commit que identifica el artefacto (4 a 80 caracteres)"
  type        = string
  validation {
    condition     = can(regex("^[A-Za-z0-9._-]{4,80}$", var.build_ref))
    error_message = "build_ref debe tener 4 a 80 caracteres: letras, numeros, punto, guion o guion bajo."
  }
}

variable "app_version" {
  description = "Version funcional del Portal U3 que debe devolver /api/check"
  type        = string
  default     = "et"
  validation {
    condition     = can(regex("^[A-Za-z0-9._-]{2,40}$", var.app_version))
    error_message = "app_version debe tener 2 a 40 caracteres: letras, numeros, punto, guion o guion bajo."
  }
}

variable "instance_type" {
  description = "Tipo de instancia admitido por la guia de Learner Lab"
  type        = string
  default     = "t3.micro"
}

variable "instance_profile_name" {
  description = "Perfil de instancia autorizado del laboratorio (no se crea ni modifica IAM)"
  type        = string
  default     = "LabInstanceProfile"
}

variable "allowed_cidrs" {
  description = "Origenes autorizados hacia el ALB (CIDR /32 del operador y del observador). Nunca 0.0.0.0/0"
  type        = list(string)
  validation {
    condition     = length(var.allowed_cidrs) > 0 && alltrue([for c in var.allowed_cidrs : can(cidrnetmask(c)) && c != "0.0.0.0/0"])
    error_message = "allowed_cidrs requiere al menos un CIDR valido y no puede incluir 0.0.0.0/0."
  }
}

variable "crear_asg" {
  description = "Etapa 2: crea el ASG, la politica y las alarmas de escalamiento. En la etapa 1 (false) no hay instancias"
  type        = bool
  default     = false
}

variable "capacidad_inicial" {
  description = "Capacidad inicial del grupo (la gestiona Terraform solo al crear el ASG)"
  type        = number
  default     = 2
}

variable "capacidad_minima" {
  description = "Capacidad minima admisible del grupo"
  type        = number
  default     = 2
}

variable "capacidad_maxima" {
  description = "Capacidad maxima del grupo"
  type        = number
  default     = 3
}

variable "replacement_reserve" {
  description = "Posiciones reservadas para reemplazos y rebalanceos (1 a 3). Maximo del grupo + reserva <= 6"
  type        = number
  default     = 2
  validation {
    condition     = var.replacement_reserve >= 1 && var.replacement_reserve <= 3 && var.capacidad_maxima + var.replacement_reserve <= 6
    error_message = "La reserva debe estar entre 1 y 3 y capacidad_maxima + reserva no puede superar 6 EC2."
  }
}

variable "sesion_persistente_segundos" {
  description = "Persistencia de sesion del Target Group (cookie del ALB), 1 s a 7 dias"
  type        = number
  default     = 86400
  validation {
    condition     = var.sesion_persistente_segundos >= 1 && var.sesion_persistente_segundos <= 604800
    error_message = "La duracion de la cookie debe estar entre 1 y 604800 s."
  }
}

variable "mantenimiento_min_sano" {
  description = "Porcentaje minimo de capacidad sana durante un reemplazo (100 = lanzar antes de terminar)"
  type        = number
  default     = 100
  validation {
    condition     = var.mantenimiento_min_sano >= 0 && var.mantenimiento_min_sano <= 100
    error_message = "mantenimiento_min_sano debe estar entre 0 y 100."
  }
}

variable "mantenimiento_max_sano" {
  description = "Porcentaje maximo durante un reemplazo. Con el grupo al maximo no puede superar maximo + reserva (<= 6 EC2)"
  type        = number
  default     = 150
  validation {
    condition     = var.mantenimiento_max_sano > var.mantenimiento_min_sano && var.mantenimiento_max_sano <= 200 && ceil(var.capacidad_maxima * var.mantenimiento_max_sano / 100) <= var.capacidad_maxima + var.replacement_reserve
    error_message = "max_sano debe superar a min_sano, no pasar de 200 y, con el grupo al maximo, no superar maximo + reserva (<= 6 EC2)."
  }
}

variable "cpu_target" {
  description = "Objetivo de CPU promedio del grupo (%) para la politica de seguimiento de destino"
  type        = number
  default     = 40
}

variable "warmup_seconds" {
  description = "Calentamiento de instancias nuevas para la politica de escalamiento (s)"
  type        = number
  default     = 120
}

variable "health_grace_seconds" {
  description = "Gracia de salud ELB del ASG (s); debe superar el tiempo de bootstrap"
  type        = number
  default     = 360
}

variable "max_load_seconds" {
  description = "Techo de duracion de la carga del paquete ET (5 a 600 s)"
  type        = number
  default     = 600
}

variable "max_cpu_percent" {
  description = "Techo de ocupacion nominal por proceso de carga del paquete ET (10 a 90)"
  type        = number
  default     = 90
}

variable "max_workers" {
  description = "Procesos de carga maximos (1 o 2)"
  type        = number
  default     = 2
}

variable "force_destroy_bucket" {
  description = "Permite destruir el bucket de coordinacion aunque tenga objetos (descargar los registros antes)"
  type        = bool
  default     = true
}
