# Plan previo de ensayos U3 (E02) — para autorización docente

**Alumno:** a005 · **Curso:** c50 · **X:** 5 · **Región:** us-east-1 · **Prefijo:** `na-u3-c50-a005`
**Autorización docente:** _pendiente_ (fecha/hora y medio: _completar al recibirla_)

## 1. Capacidad y límite de seis EC2 totales

| Dato | Valor | Justificación |
|---|---|---|
| Capacidad inicial / mínima / máxima | 2 / 2 / 4 | Dos zonas (1a y 1b); margen de crecimiento de 2 sobre la base |
| Reserva de reemplazo (`replacement_reserve`) | 2 | Máximo del grupo (4) + reserva (2) = 6. La política de mantenimiento (mín. 100 % / máx. 200 %) lanza la sustituta antes de terminar la afectada |
| EC2 ajenas al ASG | 0 | Inventario previo en us-east-1 y us-west-2 (`u3_inventario.sh`), incluidas pending/stopped |
| Tipo de instancia | t3.micro (2 vCPU) | Usado en U2; admitido por la guía. Monitoreo detallado (1 min) activado: necesario para que la métrica llegue dentro de la ventana; se pide autorización de su costo |
| Presupuesto | consumo estimado máximo por ensayo: menos de 1 USD (4 t3.micro, ALB y monitoreo detallado durante ≈ 1 h) | Estimación; se contrasta con el saldo del laboratorio antes y después (el saldo puede tener retraso) |
| Sesión | iniciar solo con ≥ 90 min restantes por ensayo | Condición de detención: si no alcanza para ejecutar y cerrar, no se inicia |

## 2. Ensayo de demanda y autoescalamiento

| Grupo | Declaración |
|---|---|
| Métrica y política | `AWS/EC2 CPUUtilization`, promedio del grupo, periodo 60 s; política de seguimiento de destino, objetivo **25 %**; calentamiento 120 s |
| Carga | Botón **Generar carga** sobre **una** instancia: **2 procesos al 70 % nominal durante 300 s** (techos del paquete). Con 2 vCPU equivale a ≈ 70 % de esa instancia; con 2 instancias el promedio esperado es ≈ 36 % (> 25 %). No garantiza el escalamiento: se contrasta con la métrica real |
| Aumento esperado | CPU promedio sobre 25 % durante 3 muestras de 1 min → el servicio aumenta la capacidad (esperado: 3 instancias) |
| Reducción esperada | Tras terminar la carga, CPU baja del objetivo; la alarma baja del servicio exige ≈ 15 muestras de 1 min → vuelta a 2 instancias, sin bajar del mínimo |
| Tiempos | Registro previo ≥ 5 min; carga 5 min; aumento esperado entre 4 y 12 min tras iniciar; reducción esperada entre 15 y 35 min tras terminar la carga; tramo posterior de estabilidad ≥ 10 min. **Duración total prevista: ≈ 60–75 min** |
| Aceptación | Instancia(s) nueva(s) con ID distinto, bootstrap completo y destino sano; `/api/check` 200 con identidad, `app_version` y `build` esperados; capacidad final = 2; sin superar 4 en el grupo ni 6 en total |
| Detención | Detener carga si el panel falla o se alcanzan 6 posiciones ocupadas; no iniciar si la base no está sana. Sin cambios manuales de capacidad |
| Contingencia | Si no hay aumento tras 15 min de carga terminada, se registra el resultado y se solicita al docente revisar el plan antes de repetir; no se fuerza `desired_capacity` |

## 3. Ensayo de falla y remediación

| Grupo | Declaración |
|---|---|
| Condición | HTTP 503 persistente en `/health` y `/api/check` en **una** instancia, mediante **Iniciar falla controlada** (se escribe `FALLA i-…` con el ID mostrado) |
| Señal y controlador | Salud ELB del Target Group (`/health`, intervalo 10 s, 2 fallos) → el ASG (`health_check_type = ELB`) marca la instancia no sana y la **reemplaza** |
| Condiciones iniciales | Capacidad 2, ambos destinos sanos, ambas instancias `InService` desde hace más que la gracia (360 s) según actividad del ASG; inventario dentro de seis; sin otro ensayo |
| Tiempos esperados | Detección ≈ 20–40 s; reemplazo lanzado en < 5 min; sustituta `InService` y sana en < 12 min; **ventana de observación 25 min** (+ 10 min de estabilidad) |
| Aceptación | ID nuevo ≠ ID afectado; capacidad 2 con 2 destinos sanos; `/api/check` 200 por el ALB con identidad/versión esperadas; cierre solo cuando el ID afectado ya no figura entre las instancias en servicio |
| Tolerancia de degradación | Se conserva y explica cualquier 503/timeout; no se exige una ventana sin errores. Se espera degradación mientras el ALB retira el destino (≈ 20–40 s) |
| Contingencia | Si no hay reemplazo en 15 min desde `unhealthy`, se registra el instante y se detiene el ensayo; cualquier intervención manual se separa de la remediación automática |

## 4. Registro y observación (ambos ensayos)

| Dato | Valor |
|---|---|
| ID de ensayo | el que asigna el Portal al iniciar (se registra tras la respuesta) |
| Observador HTTP | `observacion/u3_http.sh` (CloudShell): `/api/check`, 1 muestra/5 s, timeout 5 s, sin reintentos, CSV íntegro |
| Observador de capacidad/salud/actividad | `observacion/u3_estado.sh`: 1 ciclo/30 s (ASG, destinos, actividades, CPU 60 s) |
| Inventario | `observacion/u3_inventario.sh` antes y después, ambas regiones |
| Panel | CloudWatch `na-u3-c50-a005-panel` (periodo 60 s; fuente y hora de última actualización visibles en cada captura) |
| Archivos de registro | independientes de la instancia afectada: CloudShell + eventos S3 `events/<id_ensayo>/` |
| Caducidad de datos | métricas con retraso ≈ 1–2 min; un dato antiguo del panel no se presenta como actual |
| Cobertura | previo ≥ 5 min (condición inicial), ensayo completo y tramo final ≥ 10 min |
