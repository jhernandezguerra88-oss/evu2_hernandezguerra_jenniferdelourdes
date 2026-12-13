#!/usr/bin/env bash
# Registro independiente de capacidad, salud de destinos, actividades del ASG y CPU (U3).
# Un ciclo cada 30 s (inicio a inicio). Un ciclo extra manual (Enter no necesario) se obtiene reiniciando.
# Uso (CloudShell): ./u3_estado.sh <asg-name> <target-group-arn> <region> salida.log
set -u
ASG="${1:?asg}"; TG="${2:?tg-arn}"; REG="${3:?region}"; OUT="${4:?salida}"
CICLO=30
trap 'echo "Registro detenido: $(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$OUT"; exit 0' INT TERM
while true; do
  t0=$(date +%s)
  {
    echo "=== $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "--- ASG (capacidad e instancias)"
    aws autoscaling describe-auto-scaling-groups --region "$REG" --auto-scaling-group-names "$ASG" \
      --query 'AutoScalingGroups[0].{Deseada:DesiredCapacity,Min:MinSize,Max:MaxSize,Instancias:Instances[].{Id:InstanceId,Estado:LifecycleState,Salud:HealthStatus,AZ:AvailabilityZone}}' --output json
    echo "--- Salud de destinos (Target Group)"
    aws elbv2 describe-target-health --region "$REG" --target-group-arn "$TG" \
      --query 'TargetHealthDescriptions[].{Id:Target.Id,Estado:TargetHealth.State,Motivo:TargetHealth.Reason}' --output json
    echo "--- Actividades recientes del ASG"
    aws autoscaling describe-scaling-activities --region "$REG" --auto-scaling-group-name "$ASG" --max-items 4 \
      --query 'Activities[].{Inicio:StartTime,Estado:StatusCode,Causa:Cause,Descripcion:Description}' --output json
    echo "--- CPU promedio del grupo (AWS/EC2, 60 s, ultimos 8 min)"
    aws cloudwatch get-metric-statistics --region "$REG" --namespace AWS/EC2 --metric-name CPUUtilization \
      --dimensions Name=AutoScalingGroupName,Value="$ASG" \
      --start-time "$(date -u -d '-8 minutes' +%Y-%m-%dT%H:%M:%SZ)" --end-time "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
      --period 60 --statistics Average \
      --query 'sort_by(Datapoints,&Timestamp)[].{Hora:Timestamp,Promedio:Average}' --output json
    echo "=== fin ciclo $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  } >> "$OUT" 2>&1
  t1=$(date +%s); rest=$(( CICLO - (t1 - t0) )); [ $rest -lt 0 ] && rest=0
  sleep "$rest"
done
