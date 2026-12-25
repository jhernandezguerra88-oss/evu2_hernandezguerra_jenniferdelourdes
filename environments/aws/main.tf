data "aws_caller_identity" "current" {}

# Estrategia de reemplazo (heredada de U2): un ASG por version. local.asg_name incluye app_version;
# al cambiarla se crea un ASG nuevo detras del mismo ALB/Target Group y el anterior se retira cuando
# el nuevo tiene destinos sanos (create_before_destroy + min_elb_capacity).
locals {
  alumno = format("a%03d", var.x)

  # Recursos heredados de U2 conservan su prefijo; los recursos nuevos de U3 usan na-u3.
  prefix_u2    = "na-u2-${var.curso}-${local.alumno}"
  prefix       = "na-u3-${var.curso}-${local.alumno}"
  asg_name     = "${local.prefix}-asg-${var.app_version}"
  coord_prefix = "${local.prefix}/control"

  tags_u2 = {
    proyecto  = "NexoAndes"
    fase      = "U2"
    alumno    = local.alumno
    curso     = var.curso
    proveedor = "aws"
  }

  tags = {
    proyecto  = "NexoAndes"
    fase      = "U3"
    alumno    = local.alumno
    curso     = var.curso
    proveedor = "aws"
  }

  # Unica entrada del bootstrap (paquete Portal ET 1.0.0, misma interfaz que U3): JSON sin secretos. El token del operador
  # NO se declara aqui: se carga en S3 fuera del repositorio y de Terraform.
  portal_u3_config = {
    student             = local.alumno
    course              = var.curso
    x                   = var.x
    build               = var.build_ref
    app_version         = var.app_version
    account_id          = data.aws_caller_identity.current.account_id
    aws_region          = var.aws_region
    asg_name            = local.asg_name
    target_group_arn    = module.compute.target_group_arn
    coord_bucket        = module.coordination.bucket_id
    coord_prefix        = local.coord_prefix
    instance_limit      = 6
    replacement_reserve = var.replacement_reserve
    max_load_seconds    = var.max_load_seconds
    max_cpu_percent     = var.max_cpu_percent
    max_workers         = var.max_workers
  }

  portal_user_data = templatefile(
    "${path.module}/templates/user_data_et.sh.tpl",
    { portal_config_b64 = base64encode(jsonencode(local.portal_u3_config)) }
  )
}

module "network" {
  source = "../../modules/aws_network"

  prefix        = local.prefix_u2
  vpc_cidr      = "10.${var.x}.0.0/16"
  allowed_cidrs = var.allowed_cidrs
  subnets = {
    a = { cidr = "10.${var.x}.10.0/24", az = "${var.aws_region}a" }
    b = { cidr = "10.${var.x}.20.0/24", az = "${var.aws_region}b" }
  }
}

module "coordination" {
  source = "../../modules/aws_coordination"

  prefix        = local.prefix
  force_destroy = var.force_destroy_bucket
  tags          = local.tags
}

# Etapa 2: el ASG solo se crea cuando el bucket existe y el token privado ya fue cargado.
data "aws_s3_objects" "control" {
  count = var.crear_asg ? 1 : 0

  bucket = module.coordination.bucket_id
  prefix = "${local.coord_prefix}/"
}

module "compute" {
  source = "../../modules/aws_compute"

  prefix                = local.prefix_u2
  asg_name              = local.asg_name
  ec2_name              = "${local.prefix}-ec2"
  vpc_id                = module.network.vpc_id
  subnet_ids            = module.network.subnet_ids
  alb_sg_id             = module.network.alb_sg_id
  instance_sg_id        = module.network.instance_sg_id
  instance_type         = var.instance_type
  instance_profile_name = var.instance_profile_name
  user_data             = local.portal_user_data
  crear_asg             = var.crear_asg
  token_presente        = var.crear_asg ? contains(data.aws_s3_objects.control[0].keys, "${local.coord_prefix}/operator.json") : false
  capacidad_inicial     = var.capacidad_inicial
  capacidad_minima      = var.capacidad_minima
  capacidad_maxima      = var.capacidad_maxima
  cpu_target            = var.cpu_target
  warmup_seconds        = var.warmup_seconds
  health_grace_seconds  = var.health_grace_seconds
  tags                  = local.tags
  policy_name           = "${local.prefix}-cpu-seguimiento"

  sesion_persistente_segundos = var.sesion_persistente_segundos
  mantenimiento_min_sano      = var.mantenimiento_min_sano
  mantenimiento_max_sano      = var.mantenimiento_max_sano
}

module "monitoring" {
  source = "../../modules/aws_monitoring"

  prefix           = local.prefix
  aws_region       = var.aws_region
  asg_name         = local.asg_name
  alb_arn_suffix   = module.compute.alb_arn_suffix
  tg_arn_suffix    = module.compute.target_group_arn_suffix
  cpu_target       = var.cpu_target
  capacidad_minima = var.capacidad_minima
  tags             = local.tags
}
