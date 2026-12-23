# Ubuntu Server 24.04 LTS x86_64 (requisito del paquete U3); propietario: Canonical.
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_launch_template" "this" {
  # user_data: el artefacto supera 16 KiB sin comprimir, se usa base64gzip sin otro base64encode.
  name_prefix   = "${var.prefix}-lt-"
  image_id      = data.aws_ami.ubuntu.id
  instance_type = var.instance_type
  user_data     = base64gzip(var.user_data)

  iam_instance_profile {
    name = var.instance_profile_name
  }

  # Monitoreo detallado (1 min): necesario para que la politica observe la carga dentro de la ventana.
  monitoring {
    enabled = true
  }

  vpc_security_group_ids = [var.instance_sg_id]

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required" # IMDSv2 obligatorio
    http_put_response_hop_limit = 1
  }

  tag_specifications {
    resource_type = "instance"
    tags = merge(var.tags, {
      Name = var.ec2_name
    })
  }

  tag_specifications {
    resource_type = "volume"
    tags          = var.tags
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_lb" "this" {
  #checkov:skip=CKV2_AWS_20:Portal HTTP 80 por diseno (Anexo 1); sin dominio ni certificado en el laboratorio
  #checkov:skip=CKV_AWS_91:Logs de acceso del ALB fuera de alcance (requieren bucket S3 con politica dedicada)
  #checkov:skip=CKV_AWS_150:Proteccion contra eliminacion incompatible con el destroy exigido al cierre
  #checkov:skip=CKV2_AWS_28:WAF fuera del alcance de la Fase U2
  name                       = substr("${var.prefix}-alb", 0, 32)
  load_balancer_type         = "application"
  security_groups            = [var.alb_sg_id]
  subnets                    = var.subnet_ids
  drop_invalid_header_fields = true
  tags                       = { Name = "${var.prefix}-alb" }
}

resource "aws_lb_target_group" "this" {
  #checkov:skip=CKV_AWS_378:HTTP entre ALB e instancias por diseno (Anexo 1); sin certificados en el laboratorio
  name     = substr("${var.prefix}-tg", 0, 32)
  port     = 80
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  health_check {
    path                = "/health"
    matcher             = "200"
    interval            = 10
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }

  # Persistencia de sesion (retro U3, CE7): el Portal exige que la confirmacion
  # llegue a la misma instancia que inicio el ensayo. Antes se activo a mano en consola.
  stickiness {
    enabled         = true
    type            = "lb_cookie"
    cookie_duration = var.sesion_persistente_segundos
  }

  deregistration_delay = 30
  tags                 = { Name = "${var.prefix}-tg" }
}

resource "aws_lb_listener" "http" {
  #checkov:skip=CKV_AWS_2:Listener HTTP 80 por diseno (Anexo 1); sin dominio ni certificado en el laboratorio
  #checkov:skip=CKV_AWS_103:No aplica: no hay listener HTTPS
  load_balancer_arn = aws_lb.this.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.this.arn
  }
}

resource "aws_autoscaling_group" "this" {
  count = var.crear_asg ? 1 : 0

  name                = var.asg_name
  min_size            = var.capacidad_minima
  max_size            = var.capacidad_maxima
  desired_capacity    = var.capacidad_inicial
  vpc_zone_identifier = var.subnet_ids
  target_group_arns   = [aws_lb_target_group.this.arn]

  # La remediacion la ejecuta el ASG: salud ELB habilitada + reemplazo.
  health_check_type         = "ELB"
  health_check_grace_period = var.health_grace_seconds
  default_instance_warmup   = var.warmup_seconds
  min_elb_capacity          = var.capacidad_inicial
  wait_for_capacity_timeout = "15m"

  metrics_granularity = "1Minute"
  enabled_metrics = [
    "GroupMinSize",
    "GroupMaxSize",
    "GroupDesiredCapacity",
    "GroupInServiceInstances",
    "GroupPendingInstances",
    "GroupTerminatingInstances",
    "GroupTotalInstances",
  ]

  launch_template {
    id      = aws_launch_template.this.id
    version = aws_launch_template.this.latest_version
  }

  # Un reemplazo por salud lanza la sustituta antes de terminar la instancia afectada.
  # El techo (max_healthy) se valida en la raiz contra maximo + reserva <= 6 EC2.
  instance_maintenance_policy {
    min_healthy_percentage = var.mantenimiento_min_sano
    max_healthy_percentage = var.mantenimiento_max_sano
  }

  dynamic "tag" {
    for_each = merge(var.tags, { Name = var.ec2_name })
    content {
      key                 = tag.key
      value               = tag.value
      propagate_at_launch = true
    }
  }

  lifecycle {
    # Reemplazo blue-green por version (U2): el ASG nuevo debe cumplir min_elb_capacity
    # (destinos sanos) antes de destruir el anterior. Instance Refresh no se usa: la SCP del
    # laboratorio deniega autoscaling:StartInstanceRefresh.
    create_before_destroy = true

    # Atributo que modifica el controlador de escalamiento: Terraform no lo revierte.
    ignore_changes = [desired_capacity]

    precondition {
      condition     = var.token_presente
      error_message = "Falta operator.json en el prefijo de control del bucket. Cargarlo (fuera de Git y Terraform) antes de crear el ASG."
    }
  }
}

resource "aws_autoscaling_policy" "cpu" {
  count = var.crear_asg ? 1 : 0

  name                      = var.policy_name
  autoscaling_group_name    = aws_autoscaling_group.this[0].name
  policy_type               = "TargetTrackingScaling"
  estimated_instance_warmup = var.warmup_seconds

  target_tracking_configuration {
    target_value = var.cpu_target

    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
  }
}
