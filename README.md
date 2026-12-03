# Porras · backend

Parte pública de **Porras**, la app de porras entre amigos
(https://luisserrano.pro/porras/). La app está en un repositorio privado.

| Carpeta | Qué es |
|---|---|
| `packages/porras_core/` | Modelos (porra, pregunta, apuesta, partido) y cálculo de puntos. Dart puro, sin Flutter. Lo usan la app y el script. |
| `bin/sincronizar.dart` | Trae los partidos de [football-data.org](https://www.football-data.org), los guarda en Firestore y resuelve las preguntas de los partidos terminados. |
| `.github/workflows/sincronizar.yml` | Ejecuta el script cada 15 minutos con GitHub Actions. |

No usa Cloud Functions, así que el proyecto de Firebase puede seguir en el
**plan gratuito (Spark)**: el script escribe en Firestore desde GitHub Actions
con una cuenta de servicio.

## Puesta en marcha (una sola vez)

### 1. Cuenta de servicio de Firebase

1. Consola de Firebase → ⚙️ **Configuración del proyecto → Cuentas de servicio**.
2. **Generar nueva clave privada**. Se descarga un `.json`.
3. **No lo subas nunca a ningún repositorio.** Este repo ignora los `.json` por
   si acaso, pero guárdalo fuera de la carpeta.

### 2. Secretos del repositorio

En GitHub: **Settings → Secrets and variables → Actions → New repository secret**

| Nombre | Valor |
|---|---|
| `FOOTBALL_DATA_TOKEN` | La clave de football-data.org |
| `FIREBASE_SERVICE_ACCOUNT` | El contenido completo del `.json` de la cuenta de servicio |

Opcional, en la pestaña **Variables**: `COMPETICIONES` con los códigos
separados por comas (por defecto `PD,CL`: LaLiga y Champions). Otros del plan
gratuito: `PL` (Premier), `SA` (Serie A), `BL1` (Bundesliga), `FL1` (Ligue 1),
`WC` (Mundial), `EC` (Eurocopa).

### 3. Probarlo

**Actions → Sincronizar partidos → Run workflow**. En el registro debe salir el
número de partidos de cada competición. Mientras falten los secretos, el
trabajo termina con un aviso pero sin error.

## Cómo resuelve las preguntas

1. Guarda en `partidos/{id}` los partidos de los últimos 3 días y los
   próximos 21 (solo escribe los que han cambiado).
2. Si un partido cambia de hora, mueve el cierre de las preguntas aún abiertas.
3. Cuando un partido termina, busca las preguntas con ese `partidoId`
   (consulta de grupo de colecciones), pone el resultado (el de los 90
   minutos), calcula los puntos con `porras_core` y actualiza la
   clasificación. Si el admin ya había puesto el resultado a mano, no lo toca.

## Avisos

- Los registros de Actions de un repo público los puede ver cualquiera: el
  script solo escribe recuentos, nunca datos de las porras.
- GitHub desactiva los trabajos programados si el repo pasa **60 días sin
  actividad**. Si ocurre, se reactiva desde la pestaña Actions.
- El cron de GitHub no es puntual: puede retrasarse unos minutos.

## Usar `porras_core` desde la app

```yaml
dependencies:
  porras_core:
    git:
      url: https://github.com/luisserranopro/porras-backend
      path: packages/porras_core
      ref: main
```

Datos de fútbol: [football-data.org](https://www.football-data.org).
