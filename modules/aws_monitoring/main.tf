# Alarmas INFORMATIVAS: sin acciones. La accion automatica de escalamiento la
# ejecutan las alarmas que crea el servicio para la politica de seguimiento de
# destino (nombres TargetTracking-...), no estas.
resource "aws_cloudwatch_metric_alarm" "cpu_alta" {
  alarm_name          = "${var.prefix}-info-cpu-alta"
  alarm_description   = "Informativa: CPU promedio del grupo en o sobre el objetivo de la politica. Sin accion."
  namespace           = "AWS/EC2"
  metric_name         = "CPUUtilization"
  dimensions          = { AutoScalingGroupName = var.asg_name }
  statistic           = "Average"
  period              = 60
  evaluation_periods  = 2
  threshold           = var.cpu_target
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "missing"
  tags                = var.tags
}

resource "aws_cloudwatch_metric_alarm" "destinos_no_sanos" {
  alarm_name          = "${var.prefix}-info-destinos-no-sanos"
  alarm_description   = "Informativa: al menos un destino del Target Group no esta sano. La correccion la ejecuta el ASG por salud ELB, no esta alarma."
  namespace           = "AWS/ApplicationELB"
  metric_name         = "UnHealthyHostCount"
  dimensions          = { TargetGroup = var.tg_arn_suffix, LoadBalancer = var.alb_arn_suffix }
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 1
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "missing"
  tags                = var.tags
}

resource "aws_cloudwatch_metric_alarm" "capacidad_bajo_minimo" {
  alarm_name          = "${var.prefix}-info-capacidad-bajo-minimo"
  alarm_description   = "Informativa: instancias en servicio por debajo de la capacidad minima declarada. Sin accion."
  namespace           = "AWS/AutoScaling"
  metric_name         = "GroupInServiceInstances"
  dimensions          = { AutoScalingGroupName = var.asg_name }
  statistic           = "Minimum"
  period              = 60
  evaluation_periods  = 1
  threshold           = var.capacidad_minima
  comparison_operator = "LessThanThreshold"
  treat_missing_data  = "missing"
  tags                = var.tags
}

resource "aws_cloudwatch_dashboard" "this" {
  dashboard_name = "${var.prefix}-panel"
  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "text"
        x      = 0
        y      = 0
        width  = 24
        height = 2
        properties = {
          markdown = "**NexoAndes U3 - panel operativo.** Fuente: CloudWatch (AWS/EC2 con monitoreo detallado de 1 minuto, AWS/AutoScaling y AWS/ApplicationELB). Periodo 60 s. Un hueco en una linea es ausencia de dato, no cero ni salud. Eventos del controlador: aws autoscaling describe-scaling-activities."
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 2
        width  = 12
        height = 6
        properties = {
          title   = "Demanda: CPU promedio del grupo (%)"
          region  = var.aws_region
          view    = "timeSeries"
          stat    = "Average"
          period  = 60
          metrics = [["AWS/EC2", "CPUUtilization", "AutoScalingGroupName", var.asg_name]]
          yAxis   = { left = { min = 0, max = 100 } }
          annotations = {
            horizontal = [{ label = "objetivo de la politica", value = var.cpu_target }]
          }
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 2
        width  = 12
        height = 6
        properties = {
          title  = "Capacidad del grupo (instancias)"
          region = var.aws_region
          view   = "timeSeries"
          stat   = "Average"
          period = 60
          metrics = [
            ["AWS/AutoScaling", "GroupDesiredCapacity", "AutoScalingGroupName", var.asg_name],
            [".", "GroupInServiceInstances", ".", "."],
            [".", "GroupPendingInstances", ".", "."],
            [".", "GroupTerminatingInstances", ".", "."],
            [".", "GroupMinSize", ".", "."],
            [".", "GroupMaxSize", ".", "."],
          ]
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 8
        width  = 12
        height = 6
        properties = {
          title  = "Salud de destinos del Target Group"
          region = var.aws_region
          view   = "timeSeries"
          stat   = "Average"
          period = 60
          metrics = [
            ["AWS/ApplicationELB", "HealthyHostCount", "TargetGroup", var.tg_arn_suffix, "LoadBalancer", var.alb_arn_suffix],
            [".", "UnHealthyHostCount", ".", ".", ".", "."],
          ]
        }
      },
      {
        type   = "alarm"
        x      = 12
        y      = 8
        width  = 12
        height = 6
        properties = {
          title = "Alarmas informativas (sin accion)"
          alarms = [
            aws_cloudwatch_metric_alarm.cpu_alta.arn,
            aws_cloudwatch_metric_alarm.destinos_no_sanos.arn,
            aws_cloudwatch_metric_alarm.capacidad_bajo_minimo.arn,
          ]
        }
      },
    ]
  })
}
