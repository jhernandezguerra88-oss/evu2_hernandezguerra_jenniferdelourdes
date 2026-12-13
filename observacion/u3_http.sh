#!/usr/bin/env bash
# Observador HTTP independiente (U3). Una peticion cada CAD segundos (5 por defecto), timeout 5 s, SIN reintentos.
# Mismo endpoint en todo el ensayo: <ALB>/api/check. Guarda tambien los fallos.
# Uso (CloudShell): ./u3_http.sh http://<dns-del-alb> salida.csv
# Iniciar >= 5 min antes de la prueba y detener (Ctrl+C) solo tras el tramo de estabilidad del plan.
set -u
BASE="${1:?uso: $0 http://<alb> salida.csv}"
OUT="${2:?uso: $0 http://<alb> salida.csv}"
CAD="${CAD:-5}"
URL="${BASE%/}/api/check"
TMP=$(mktemp)
trap 'rm -f "$TMP" "$TMP.err"; echo "Observacion detenida: $(date -u +%Y-%m-%dT%H:%M:%SZ)" | tee -a "$OUT.fin"; exit 0' INT TERM

echo "utc_inicio,http_code,tiempo_s,instance_id,app_version,build,functional,error" > "$OUT"
echo "Inicio de observacion: $(date -u +%Y-%m-%dT%H:%M:%SZ) -> $URL (cadencia ${CAD}s, timeout 5s)"
while true; do
  t0=$(date +%s.%N)
  ts=$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)
  res=$(curl -sS -m 5 -o "$TMP" -w '%{http_code},%{time_total}' "$URL" 2>"$TMP.err"); rc=$?
  err=""
  if [ $rc -ne 0 ]; then err=$(tr -d '\n,' < "$TMP.err"); res="000,5.000"; : > "$TMP"; fi
  iid=$(jq -r '.identity.instanceId // "NA"' "$TMP" 2>/dev/null || echo NA)
  ver=$(jq -r '.app_version // "NA"' "$TMP" 2>/dev/null || echo NA)
  bld=$(jq -r '.build // "NA"' "$TMP" 2>/dev/null || echo NA)
  fun=$(jq -r '.functional // "NA"' "$TMP" 2>/dev/null || echo NA)
  echo "$ts,$res,${iid:-NA},${ver:-NA},${bld:-NA},${fun:-NA},$err" >> "$OUT"
  t1=$(date +%s.%N)
  rest=$(awk -v a="$t0" -v b="$t1" -v c="$CAD" 'BEGIN{d=c-(b-a); if(d<0)d=0; printf "%.3f", d}')
  sleep "$rest"
done
