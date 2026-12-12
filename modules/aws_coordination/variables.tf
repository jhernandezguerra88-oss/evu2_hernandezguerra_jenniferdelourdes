variable "prefix" {
  type = string
}

variable "force_destroy" {
  description = "Permite retirar el bucket con objetos (conservar antes los registros depurados)"
  type        = bool
}

variable "tags" {
  type = map(string)
}
