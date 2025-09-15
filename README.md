# UT2 - Demo: Replicación, Reintentos, Autenticación y Autorización

## Requisitos
- Docker y docker-compose instalados.
- (Opcional) `jq` en el host para salida JSON bonita.

## Levantar demo
1. `./run.sh`
2. Esperar a que arranquen servicios.
3. `./demo.sh` — ejecuta pasos de la demo (registros, login, creación de tarea, llamadas con reintentos).

## Qué demuestra esto
- **Replicación (múltiples copias de cómputo):** nginx balancea entre `api1` y `api2`. Hacé `curl http://localhost:8080/health` repetidas veces y verás `instance: api1` o `api2`.
- **Reintentos:** al crear una tarea se llama al servicio `notifier` que falla ~50% de las veces. La API reintenta hasta 3 veces con backoff exponencial antes de decidir que falló.
- **Autenticación:** endpoints `/auth/register` y `/auth/login` con JWT.
- **Autorización:** `DELETE /tasks/:id` solo para rol `admin`.

## Para demostrar falla y conmutación
- Parar `api1`: `docker stop api1`. Luego hacer `curl http://localhost:8080/health` y verás que nginx responde desde `api2`.
