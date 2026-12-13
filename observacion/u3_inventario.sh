#!/usr/bin/env bash
# Inventario previo/posterior (U3): EC2 no terminadas y ASG con capacidad deseada en AMBAS regiones.
# Regla del curso: EC2 ajenas + maximo ASG + reserva <= 6. Cuenta tambien pending/stopping/stopped.
# Uso (CloudShell): ./u3_inventario.sh [salida.log] (por defecto inventario.log)
set -u
OUT="${1:-inventario.log}"
{
  echo "=== Inventario $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  for R in us-east-1 us-west-2; do
    echo "--- Region $R: EC2 no terminadas"
    aws ec2 describe-instances --region "$R" \
      --filters "Name=instance-state-name,Values=pending,running,stopping,stopped,shutting-down" \
      --query 'Reservations[].Instances[].{Id:InstanceId,Estado:State.Name,Tipo:InstanceType,AZ:Placement.AvailabilityZone}' --output table
    echo "--- Region $R: ASG (capacidad deseada)"
    aws autoscaling describe-auto-scaling-groups --region "$R" \
      --query 'AutoScalingGroups[].{Nombre:AutoScalingGroupName,Deseada:DesiredCapacity,Min:MinSize,Max:MaxSize}' --output table
  done
  echo "=== fin inventario $(date -u +%Y-%m-%dT%H:%M:%SZ)"
} 2>&1 | tee -a "$OUT"
