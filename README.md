# Examen Transversal Final NexoAndes: cambio a la versión `et` con continuidad, demanda y remediación (AWS)

**Estudiante:** Jennifer de Lourdes Hernández Guerra · **Asignatura:** Automatización de Infraestructura con IaC (IC106TICL) · **Sección:** 50
**Identidad de laboratorio:** X = 5 · alumno `a005` · curso `c50` · prefijo `na-u3-c50-a005` · región `us-east-1`

> **Alcance:** la ejecución operacional del examen se realiza solo en AWS. El docente indicó en la clase de preparación (semana 11) que en Azure no se solicita ni se prueba nada; este repositorio no contiene una definición Azure y el cambio no crea, modifica ni consulta recursos Azure.

> **Paquete del Portal y segunda ejecución (declaración):** la primera ejecución (04:56Z–08:37Z) usó el paquete Portal U3 0.1.2 del repositorio (techos 70 % y 300 s), porque el enunciado indica "Use el paquete Portal U3". Después de cerrarla encontré en EVA el anexo oficial `Anexos_Examen_Transversal_1.zip` (paquete Portal ET 1.0.0, techos 90 % y 600 s). Lo incorporé en el PR #10 y repetí **solo el ensayo de demanda** el mismo día (18:29Z–20:28Z), **fuera de la ventana de 6 horas y sin autorización del docente**, que no respondió a la consulta. Asumo esa decisión. Los resultados de la primera ejecución se mantienen tal como se observaron; los de la segunda se presentan aparte.

## Cambio evaluado (examen, 25-12-2026)

![Diagrama del cambio](docs/diagrama_examen.png)

| Elemento | Base (versión recuperable) | Después del cambio |
|---|---|---|
| Commit / etiqueta | `f0c2a1b` · etiqueta `base-u3-v1` | merge del PR #8 `ea6521e` |
| Versión del Portal (`app_version`) | `u3-v1` | `et` (build = commit del merge) |
| ASG | `na-u3-c50-a005-asg-u3-v1`, 2/2/4 | `na-u3-c50-a005-asg-et`, mínimo 2 / deseado 2 / máximo 3 |
| Política | target tracking `ASGAverageCPUUtilization` 25 % | target tracking `ASGAverageCPUUtilization` **40 %**, calentamiento 120 s, métrica de 1 min |
| Paquete del Portal | U3 0.1.2 (`user_data_u3.sh.tpl`, 70 % / 300 s) | 1.ª ejecución: U3 0.1.2 · 2.ª ejecución: **ET 1.0.0** (`user_data_et.sh.tpl`, 90 % / 600 s, PR #10, `57bfe21`) |

- **Estrategia de reemplazo (heredada de U2):** un ASG por versión detrás del mismo ALB y Target Group. El nombre del ASG incluye `app_version`; al cambiarla, Terraform crea el ASG nuevo (`create_before_destroy`), espera 2 destinos sanos (`min_elb_capacity`) y recién entonces retira el anterior. El endpoint del ALB no cambia. No se usa Instance Refresh (la SCP del laboratorio lo deniega).
- **Fuente única de la versión:** `app_version` se declara solo en `environments/aws/variables.tf`; el pipeline ya no la fija. La reversión consiste en revertir el PR #8 y aplicar por el mismo flujo.
- **Plan del PR:** en eventos `pull_request` el pipeline planifica la etapa 2 desplegada (`crear_asg = true`); antes planificaba sin ASG y la aserción de salud ELB bloqueó un plan que lo habría eliminado.
- **Capacidad:** 0 EC2 previas; pico del reemplazo 4 EC2 (2 + 2); pico de remediación 3 EC2 (mantenimiento 100/150 %); máximo teórico con el grupo al tope 5 EC2 (máximo 3 × 150 %), dentro del límite de 6 EC2 / 12 vCPU.

### Resultados

| Intervención | Resultado observado |
|---|---|
| Cambio `u3-v1` → `et` (run #44) | 2 destinos sanos o más en todo momento (4 durante la transición); 99,81 % de HTTP 200 en 1046 muestras, hueco máximo 4,0 s; versión final `et` / `ea6521e` en las dos instancias nuevas; plan posterior sin cambios. |
| Ensayo de demanda (300 s, 2 procesos, 70 %) | Instancia cargada ~69 %, promedio del grupo máximo 34,95 % < 40 %: la alarma de escalamiento (3 min > 40 %) no se activó y la capacidad se mantuvo en 2, como se predijo antes de ejecutar. 100 % de HTTP 200. No se escaló manualmente. |
| Ensayo de falla | Destino no sano a los 24 s; el ASG lanzó la sustituta a los 35 s, quedó sana a 1 min 51 s y retiró la afectada por fallo de salud ELB; siempre hubo un destino sano; 99,12 % de HTTP 200 (5 × 503 en 16 s). La sustituta respondió `et` por el ALB. |
| Cierre (run #45) | Plan de destrucción revisado (25 recursos), destrucción aprobada y verificación directa en `us-east-1` y `us-west-2` sin recursos del examen. |

#### Segunda ejecución: ensayo de demanda con el paquete ET 1.0.0 (fuera de la ventana)

Criterio declarado antes de ejecutar: con 2 procesos al 90 % en una instancia, el promedio del grupo debía quedar cerca de 43–45 % (> 40 %), activar la alarma de escalamiento (3 periodos de 1 min > 40 %), llevar el grupo a 3 con la tercera instancia sana sirviendo `et`, y volver a 2 tras 15 periodos bajo 28 %, sin intervención manual.

| Hora (UTC) | Evento observado |
|---|---|
| 18:52–19:11 | Despliegue por etapas desde `57bfe21` (23 + 2 recursos); base `et` 2/2/3, 2 destinos sanos; `/api/check`: `phase ET`, `package_version 1.0.0`, `app_version et` |
| 19:26:09 | Carga: 600 s, 90 % por proceso, 2 procesos, en `i-0907c5dd141a6d277` (trial `b16f9b94…`) |
| 19:28:16 | CPU promedio del grupo 45,24 % (se mantuvo 44,3–45,3 % con 2 instancias) |
| 19:30:23 | AlarmHigh OK → ALARM |
| 19:30:28 | El ASG lanza `i-0460153303eec1ce6` (actividad completa 19:32:35); deseado 3 |
| 19:31:40 | Primera respuesta HTTP de la tercera instancia: `et` / `57bfe21` |
| 19:33:23 | AlarmHigh ALARM → OK (promedio con 3 instancias ≈ 30 %) |
| 19:36:09 | Fin de la carga |
| 19:51:50 | AlarmLow OK → ALARM |
| 19:51:56 | El ASG termina `i-066c7766750103ac9` (19:53:08); grupo 2/2, 2 destinos sanos |

- **Continuidad (observador HTTP desde el PC, cada 2 s, 19:18:06Z–20:02:31Z):** 1301 muestras; 1284 HTTP 200 (98,69 %). Las 17 respuestas fallidas fueron *timeouts* de 5 s concentrados entre 19:18:10Z y 19:20:04Z, antes de iniciar la carga, con 2 destinos sanos; no se determinó la causa (posiblemente la red local). Desde 19:20:05Z hasta el final, incluidos la carga y el escalamiento 2→3→2: 1265/1265 HTTP 200; en la ventana de carga 299/299, tiempo máximo 0,51 s. El retiro de `i-066c…` no produjo errores.
- **Plan posterior a los ensayos** (`crear_asg = true`, sin aplicar): *No changes. Your infrastructure matches the configuration.* El escalamiento no dejó deriva respecto del código.
- **Cierre:** plan de destrucción revisado (0/0/25), aprobado en el gate `production`; *Apply complete! Resources: 0 added, 0 changed, 25 destroyed*. Verificación directa a las 20:27:45Z: sin EC2, ASG, ALB, Target Groups ni bucket `na-u3`; token local eliminado.
- **Advertencia del pipeline:** GitHub avisa que `actions/checkout` y otras acciones apuntan a Node.js 20 (en desuso) y se ejecutan forzadas en Node.js 24. No afectó el resultado; queda como mejora actualizar las versiones de las acciones.

Registros: `evidencias/examen/` (primera ejecución) y `evidencias/examen2/` (segunda ejecución): CSV del observador HTTP y registros de CloudShell con el ID de cuenta oculto. Ficha: `EXAMEN_IAC_HERNANDEZ_GUERRA_JENNIFER.pdf`.

## Propósito y contenido

Este repositorio contiene el código Terraform, el pipeline de GitHub Actions, los scripts de observación y la documentación de la Evaluación Sumativa U3 (IC106TICL). Despliega en AWS Academy Learner Lab un grupo de Auto Scaling detrás de un balanceador, con política de escalamiento por CPU, remediación por salud ELB, alarmas informativas y un panel de CloudWatch. Se complementa con el Portal Operacional NexoAndes U3 (paquete docente 0.1.2) para ejecutar dos ensayos controlados y separados, uno de demanda y uno de falla. Los ensayos se ejecutaron el 14-12-2026 y la infraestructura se destruyó y verificó al terminar (ver «Resultados y estado final»).

## Estructura del repositorio

| Ruta | Contenido |
|---|---|
| `environments/aws/` | Configuración raíz de Terraform, variables, salidas y plantillas `user_data` del Portal |
| `modules/aws_network`, `aws_compute`, `aws_coordination`, `aws_monitoring` | Módulos de red y ALB, ASG con Launch Template, bucket de coordinación y monitoreo |
| `.github/workflows/terraform.yml` | Pipeline «Terraform CI/CD U3 (AWS)»: controles, plan, apply con aprobación, plan posterior y destrucción |
| `observacion/` | Observadores HTTP y de estado (bash y PowerShell), inventario y análisis |
| `docs/` | Diagrama, matriz de señales, plan de ensayos y declaración de uso de IA |
| `evidencias/` | Registros CSV del observador HTTP de ambos ensayos |

La ficha de evidencias (`EVU3_HERNANDEZ_GUERRA_JENNIFER.pdf`) se entrega aparte, junto con este repositorio en `EVU3_HERNANDEZ_GUERRA_JENNIFER.zip`.

## Arquitectura implementada

![Arquitectura U3](docs/diagrama_u3.png)

Artefacto del Portal: paquete docente **0.1.2** (`environments/aws/templates/user_data_u3.sh.tpl`, que reemplaza la 0.1.1 por la correccion de permisos del venv, error `203/EXEC`). Se registra el build realmente desplegado en cada ejecucion.

Se reutiliza la base de U2 (VPC `10.5.0.0/16`, subredes `10.5.10.0/24` y `10.5.20.0/24`, ALB, Target Group `/health`) y se agrega: bucket S3 privado de coordinación, ASG con Launch Template Ubuntu 24.04 y `LabInstanceProfile`, política de seguimiento de destino por CPU, salud ELB para remediar por reemplazo, alarmas informativas y panel CloudWatch. La clasificación de señales está en `docs/matriz_senales.md` y el plan de ensayos en `docs/plan_ensayos_U3.md`.

## Capacidad y convenciones

| Elemento | Valor |
|---|---|
| Capacidad inicial / mínima / máxima | 2 / 2 / 3 (base U3: 2 / 2 / 4) |
| Reserva de reemplazo | 2 (máximo 3 + reserva 2 = 5 EC2) |
| Política | Target tracking `ASGAverageCPUUtilization` = 40 % (base U3: 25 %), calentamiento 120 s |
| Salud | ASG con `health_check_type = ELB`, gracia 360 s; Target Group `/health`, 10 s, 2/2 |
| Mantenimiento | `instance_maintenance_policy` 100 % / 150 % (la sustituta se lanza antes de terminar la afectada) |
| Estrategia de reemplazo | Heredada de U2: ASG nuevo por versión (`na-u3-c50-a005-asg-<app_version>`) detrás del mismo ALB y Target Group, con `create_before_destroy` y `min_elb_capacity`. No se usa Instance Refresh (la SCP del laboratorio deniega `autoscaling:StartInstanceRefresh`, ejecución #8 de U2). Capacidad transitoria: 2 del ASG anterior + 2 del nuevo + reserva 2 = 6 EC2 |
| Recursos nuevos U3 | prefijo `na-u3-c50-a005`; etiquetas `proyecto=NexoAndes`, `fase=U3`, `alumno`, `curso`, `proveedor=aws` |
| Recursos heredados de U2 | VPC, subredes, SG, ALB, Target Group y Launch Template conservan el prefijo `na-u2-c50-a005` y la etiqueta `fase=U2` (no se renombran) |

**Atributos gestionados.** Terraform administra límites (`min_size`, `max_size`), salud, política y alarmas. El controlador de escalamiento modifica `desired_capacity`; por eso el ASG declara `ignore_changes = [desired_capacity]` (única exclusión, puntual) y un `apply` posterior no deshace el escalamiento.

## Despliegue por etapas (pipeline)

Variables de GitHub (Settings → Secrets and variables → Actions → Variables): `X=5`, `CURSO=c50`, `TF_STATE_BUCKET`, `AWS_REGION=us-east-1`, `ALLOWED_CIDRS` (lista JSON de `/32` del operador y del observador, p. ej. `["203.0.113.10/32"]`). Secrets: `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` (credenciales temporales del laboratorio).

1. **Etapa 1** (`aplicar = true`, `crear_asg = false`): red, ALB, Target Group, Launch Template, bucket de coordinación, alarmas y panel. No hay instancias.
2. **Token privado** (fuera de Git, Terraform, ZIP y evidencias): generar un valor aleatorio, crear `operator.json` con `{"token": "<valor>"}` y subirlo desde la consola S3 a `na-u3-c50-a005/control/operator.json` del bucket de coordinación. El contenido no se publica.
3. **Etapa 2** (`aplicar = true`, `crear_asg = true`): Terraform comprueba por listado (sin leer su contenido) que `operator.json` existe y recién entonces crea el ASG, la política y las instancias. Si falta, el plan falla con un mensaje explícito.
4. **Verificación de la base:** inventario, destinos sanos y `/api/check` con HTTP 200.

El pipeline ejecuta formato, TFLint, `validate`, Checkov (bloqueante), plan guardado con aserciones IaC (IMDSv2, sin SSH, ALB sin `0.0.0.0/0`, bucket con bloqueo de acceso público, monitoreo detallado, salud ELB), gate `production` y apply del mismo plan, más un plan posterior con `-detailed-exitcode`.

## Operación de los ensayos

1. `observacion/u3_inventario.sh` (ambas regiones) y revisión de sesión y presupuesto.
2. Observadores: HTTP desde el PC con `observacion/u3_http.ps1` (PowerShell) o desde CloudShell con `observacion/u3_http.sh http://<alb> http_<ensayo>.csv`, y `observacion/u3_estado.sh <asg> <tg-arn> us-east-1 estado_<ensayo>.log`.
3. Portal (`http://<alb>/`): **Generar carga** (demanda) o **Iniciar falla controlada** (falla), con el token del operador y los parámetros autorizados en `docs/plan_ensayos_U3.md`.
4. Observación hasta cumplir el plan; **Cerrar ensayo tras verificar** solo después de comprobar con consultas independientes.
5. Restablecer y registrar la base antes del siguiente ensayo. Los ensayos son separados.

Lección operativa (heredada de U2): CloudShell cierra la sesión tras ≈ 20 min sin actividad; los observadores se inician con la sesión recién abierta, se verifican con `ls -l` y se toca la pestaña cada 5–10 min.

## Limpieza

Descargar y depurar los registros (CSV, logs y `events/` del bucket) antes de retirar. Destruir por el pipeline (`destruir = true`, plan de destrucción + gate). Comprobar con consultas independientes en las regiones usadas que no quedan EC2, ASG, ALB, Target Groups ni el bucket. No se tocan el backend ni recursos compartidos.

## Controles de seguridad y excepciones documentadas

**Restricción de Learner Lab (bucket de coordinación).** La política de organización del laboratorio niega `s3:GetBucketObjectLockConfiguration` y el recurso `aws_s3_bucket` del proveedor AWS la ejecuta siempre al crear el bucket, por lo que el primer apply falló con `AccessDenied` (hallazgo del 12-12-2026). El bucket se crea con AWS CLI desde `terraform_data` (módulo `aws_coordination`) y su bloqueo de acceso público, cifrado SSE-S3, ciclo de vida y política solo-TLS siguen declarados como recursos de Terraform; el retiro del bucket (`force_destroy`) se ejecuta en la destrucción controlada.

Checkov se ejecuta sin exclusión global. Las excepciones puntuales (comentarios `#checkov:skip` con su motivo) están en los módulos: ALB y Target Group por HTTP 80 sin dominio ni certificado; subredes públicas por requerir salida a repositorios; y el bucket de coordinación (creado con AWS CLI, ver arriba) no es analizado como `aws_s3_bucket`; sus recursos de seguridad sí se analizan.

**Persistencia de sesión (corrección posterior a la U3).** Durante los ensayos U3 el Portal rechazó confirmaciones que llegaban a otra instancia ("La confirmacion llego a otro backend") y la persistencia de sesión se activó a mano en la consola. Desde la base del examen está declarada en el módulo `aws_compute` (`stickiness` tipo `lb_cookie`, variable `sesion_persistente_segundos`, 86 400 s por defecto) y se verifica con `aws elbv2 describe-target-group-attributes`. En la misma corrección, `instance_maintenance_policy` quedó parametrizada (mínimo 100 %, máximo 150 %) con una validación que impide que un reemplazo con el grupo al máximo supere máximo + reserva (≤ 6 EC2).

## Resultados de la Evaluación U3 (14-12-2026, antecedente)

| Ensayo | Resultado |
|---|---|
| Demanda | Carga de 300 s (2 procesos al 70 %). La alarma de la política de seguimiento activó el aumento de 2 a 3 instancias y, 17 min después de terminar la carga, la reducción a 2. El observador HTTP registró 625 muestras, todas con HTTP 200. |
| Falla | Falla controlada en una instancia: destino no sano a los 34 s, sustituta en servicio a los 3 min 8 s y terminación de la afectada por el ASG. El observador HTTP registró 408 muestras con 2 respuestas HTTP 503 en el instante de la falla. |

Un primer intento de carga (13-12-2026) no activó la alarma pese a una CPU de grupo cercana a 35 %; la causa no se determinó y el intento se conserva en la ficha. El detalle, con capturas y horas en UTC, está en la ficha de evidencias (`EVU3_HERNANDEZ_GUERRA_JENNIFER.pdf`). Los registros del observador HTTP están en `evidencias/ensayo1_http.csv` y `evidencias/ensayo2_http.csv`.

La infraestructura de la U3 se destruyó por el pipeline (run n.º 29, 25 recursos) y se comprobó con consultas directas a AWS en `us-east-1` y `us-west-2` que no quedan instancias, grupos de Auto Scaling, balanceadores, Target Groups, alarmas, paneles, plantillas ni el bucket `na-u3-c50-a005-ctrl`.

## Referencias (APA 7.ª edición)

- Amazon Web Services. (s. f.). *Target tracking scaling policies for Amazon EC2 Auto Scaling*. https://docs.aws.amazon.com/autoscaling/ec2/userguide/as-scaling-target-tracking.html
- Amazon Web Services. (s. f.). *Instance maintenance policy*. https://docs.aws.amazon.com/autoscaling/ec2/userguide/instance-maintenance-policy-overview-and-considerations.html
- Amazon Web Services. (s. f.). *Health checks for Auto Scaling instances*. https://docs.aws.amazon.com/autoscaling/ec2/userguide/health-checks-overview.html
- AWS Academy. (2025). *AWS Academy Learner Lab* [Guía actualizada el 24 de junio de 2025, descargada el 2 de noviembre de 2026].
- HashiCorp. (s. f.). *Manage AWS Auto Scaling groups*. https://developer.hashicorp.com/terraform/tutorials/aws/aws-asg

## Estado final (examen)

La infraestructura del examen se destruyó por el pipeline (run n.º 45, 25 recursos, gate `production`) y se comprobó a las 08:37:21Z con consultas directas a AWS en `us-east-1` y `us-west-2` que no quedan EC2, ASG, ALB, Target Groups, Launch Templates `na-`, VPC del proyecto, alarmas ni el bucket `na-u3-c50-a005-ctrl`. Se conserva solo el bucket del backend de estado.

La segunda ejecución (paquete ET) se destruyó por el mismo flujo (plan de destrucción de 25 recursos revisado y aprobado en `production`) y se comprobó a las 20:27:45Z que no quedan EC2, ASG, ALB, Target Groups ni el bucket de control.

## Uso de IA

Ver `docs/declaracion_ia.md`.
