output "alumno" {
  value = local.alumno
}

output "vpc_id" {
  value = module.network.vpc_id
}

output "subnet_ids" {
  value = module.network.subnet_ids
}

output "alb_dns_name" {
  value = module.compute.alb_dns_name
}

output "endpoint" {
  value = "http://${module.compute.alb_dns_name}/"
}

output "asg_name" {
  value = local.asg_name
}

output "launch_template_id" {
  value = module.compute.launch_template_id
}

output "launch_template_version" {
  value = module.compute.launch_template_version
}

output "target_group_arn" {
  value = module.compute.target_group_arn
}

output "coord_bucket" {
  value = module.coordination.bucket_id
}

output "coord_prefix" {
  value = local.coord_prefix
}

output "dashboard_name" {
  value = module.monitoring.dashboard_name
}

output "build_ref" {
  value = var.build_ref
}

output "app_version" {
  value = var.app_version
}

output "capacidad" {
  description = "Capacidad declarada: inicial/minima/maxima y reserva de reemplazo"
  value = {
    inicial = var.capacidad_inicial
    minima  = var.capacidad_minima
    maxima  = var.capacidad_maxima
    reserva = var.replacement_reserve
  }
}
