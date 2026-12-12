# NexoAndes U3 — Monitoreo, autoescalamiento y remediación automática (AWS)

**Estudiante:** Jennifer de Lourdes Hernández Guerra · **Asignatura:** Automatización de Infraestructura con IaC (IC106TICL) · **Sección:** 50
**Identidad de laboratorio:** X = 5 · alumno `a005` · curso `c50` · prefijo U3 `na-u3-c50-a005` · región `us-east-1`

> **Alcance:** las pruebas operacionales se ejecutan solo en AWS. Por indicación del docente en el chat del curso (Teams, 09-11-2026, 22:22) no se realiza Azure; por eso este repositorio no contiene una base Azure heredada y U3 no modifica ningún recurso Azure.

## Arquitectura implementada

![Arquitectura U3](docs/diagrama_u3.png)

Artefacto del Portal: paquete docente **0.1.2** (`environments/aws/templates/user_data_u3.sh.tpl`, que reemplaza la 0.1.1 por la correccion de permisos del venv, error `203/EXEC`). Se registra el build realmente desplegado en cada ejecucion.

Se reutiliza la base de U2 (VPC `10.5.0.0/16`, subredes `10.5.10.0/24` y `10.5.20.0/24`, ALB, Target Group `/health`) y se agrega: bucket S3 privado de coordinación, ASG con Launch Template Ubuntu 24.04 y `LabInstanceProfile`, política de seguimiento de destino por CPU, salud ELB para remediar por reemplazo, alarmas informativas y panel CloudWatch. La clasificación de señales está en `docs/matriz_senales.md` y el plan de ensayos en `docs/plan_ensayos_U3.md`.

## Capacidad y convenciones

| Elemento | Valor |
|---|---|
| Capacidad inicial / mínima / máxima | 2 / 2 / 4 |
| Reserva de reemplazo | 2 (máximo 4 + reserva 2 = 6 EC2 totales) |
| Política | Target tracking `ASGAverageCPUUtilization` = 25 %, calentamiento 120 s |
| Salud | ASG con `health_check_type = ELB`, gracia 360 s; Target Group `/health`, 10 s, 2/2 |
| Mantenimiento | `instance_maintenance_policy` 100 % / 200 % (la sustituta se lanza antes de terminar la afectada) |
| Recursos nuevos U3 | prefijo `na-u3-c50-a005`; etiquetas `proyecto=NexoAndes`, `fase=U3`, `alumno`, `curso`, `proveedor=aws` |
| Recursos heredados de U2 | VPC, subredes, SG, ALB, Target Group y Launch Template conservan el prefijo `na-u2-c50-a005` y la etiqueta `fase=U2` (no se renombran) |

**Atributos gestionados.** Terraform administra límites (`min_size`, `max_size`), salud, política y alarmas. El controlador de escalamiento modifica `desired_capacity`; por eso el ASG declara `ignore_changes = [desired_capacity]` (única exclusión, puntual) y un `apply` posterior no deshace el escalamiento.

## Despliegue por etapas (pipeline)

Variables de GitHub (Settings → Secrets and variables → Actions → Variables): `X=5`, `CURSO=c50`, `TF_STATE_BUCKET`, `AWS_REGION=us-east-1`, `ALLOWED_CIDRS` (lista JSON de `/32` del operador y del observador, p. ej. `["203.0.113.10/32"]`) y opcional `APP_VERSION`. Secrets: `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` (credenciales temporales del laboratorio).

1. **Etapa 1** (`aplicar = true`, `crear_asg = false`): red, ALB, Target Group, Launch Template, bucket de coordinación, alarmas y panel. No hay instancias.
2. **Token privado** (fuera de Git, Terraform, ZIP y evidencias): generar un valor aleatorio, crear `operator.json` con `{"token": "<valor>"}` y subirlo desde la consola S3 a `na-u3-c50-a005/control/operator.json` del bucket de coordinación. El contenido no se publica.
3. **Etapa 2** (`aplicar = true`, `crear_asg = true`): Terraform comprueba por listado (sin leer su contenido) que `operator.json` existe y recién entonces crea el ASG, la política y las instancias. Si falta, el plan falla con un mensaje explícito.
4. **Verificación de la base:** inventario, destinos sanos y `/api/check` con HTTP 200.

El pipeline ejecuta formato, TFLint, `validate`, Checkov (bloqueante), plan guardado con aserciones IaC (IMDSv2, sin SSH, ALB sin `0.0.0.0/0`, bucket con bloqueo de acceso público, monitoreo detallado, salud ELB), gate `production` y apply del mismo plan, más un plan posterior con `-detailed-exitcode`.

## Operación de los ensayos

1. `observacion/u3_inventario.sh` (ambas regiones) y revisión de sesión y presupuesto.
2. Observadores en CloudShell: `observacion/u3_http.sh http://<alb> http_<ensayo>.csv` y `observacion/u3_estado.sh <asg> <tg-arn> us-east-1 estado_<ensayo>.log`.
3. Portal (`http://<alb>/`): **Generar carga** (demanda) o **Iniciar falla controlada** (falla), con el token del operador y los parámetros autorizados en `docs/plan_ensayos_U3.md`.
4. Observación hasta cumplir el plan; **Cerrar ensayo tras verificar** solo después de comprobar con consultas independientes.
5. Restablecer y registrar la base antes del siguiente ensayo. Los ensayos son separados.

Lección operativa (heredada de U2): CloudShell cierra la sesión tras ≈ 20 min sin actividad; los observadores se inician con la sesión recién abierta, se verifican con `ls -l` y se toca la pestaña cada 5–10 min.

## Limpieza

Descargar y depurar los registros (CSV, logs y `events/` del bucket) antes de retirar. Destruir por el pipeline (`destruir = true`, plan de destrucción + gate). Comprobar con consultas independientes en las regiones usadas que no quedan EC2, ASG, ALB, Target Groups ni el bucket. No se tocan el backend ni recursos compartidos.

## Controles de seguridad y excepciones documentadas

Checkov se ejecuta sin exclusión global. Las excepciones puntuales (comentarios `#checkov:skip` con su motivo) están en los módulos: ALB y Target Group por HTTP 80 sin dominio ni certificado; subredes públicas por requerir salida a repositorios; y en el bucket de coordinación, registro de acceso, versionado, replicación y KMS, por tratarse de objetos efímeros de laboratorio sin claves KMS administrables en Learner Lab.

## Referencias (APA 7.ª edición)

- Amazon Web Services. (s. f.). *Target tracking scaling policies for Amazon EC2 Auto Scaling*. https://docs.aws.amazon.com/autoscaling/ec2/userguide/as-scaling-target-tracking.html
- Amazon Web Services. (s. f.). *Instance maintenance policy*. https://docs.aws.amazon.com/autoscaling/ec2/userguide/instance-maintenance-policy-overview-and-considerations.html
- Amazon Web Services. (s. f.). *Health checks for Auto Scaling instances*. https://docs.aws.amazon.com/autoscaling/ec2/userguide/health-checks-overview.html
- AWS Academy. (2025). *AWS Academy Learner Lab* [Guía actualizada el 24 de junio de 2025, descargada el 2 de noviembre de 2026].
- HashiCorp. (s. f.). *Manage AWS Auto Scaling groups*. https://developer.hashicorp.com/terraform/tutorials/aws/aws-asg

## Uso de IA

Ver `docs/declaracion_ia.md`.
