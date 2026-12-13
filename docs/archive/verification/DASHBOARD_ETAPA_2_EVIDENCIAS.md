> Archived verification procedure. Use disposable test data and check the current configuration before running it. [Current guides](../../DOCUMENTATION_INDEX.md)

# Verificar la lectura histórica de validación

En una copia desechable, compará el resumen, los registros filtrados y las frecuencias del mismo snapshot antes y después de editar el perfil. Los resultados deben conservar las definiciones históricas.

## Reglas de lectura e interpretación

- **F4 · Snapshot con JSON y SQLite.** PostgreSQL identifica la red y localiza los archivos. El resumen global usa los contadores precalculados. En las consultas de registros y agregados filtrados, las columnas físicas de `record_validation` fijan los IDs de regla de ese snapshot. `validation-stats.json` proporciona las definiciones históricas asociadas a esos IDs. La finalización escribe el resumen mediante un temporal y lo publica por renombrado para que una lectura concurrente reciba un documento completo. [Servicio de estadísticas](../../../lareferencia-core-lib/src/main/java/org/lareferencia/core/service/validation/ValidationStatisticsSQLiteService.java) · [Esquema de validación](../../../lareferencia-core-lib/src/main/java/org/lareferencia/core/repository/validation/ValidationDatabaseManager.java)
- **F4 · Evidencia parcial.** Cuando un snapshot VALID conserva solo SQLite, se recuperan IDs, resultados y agregados de sus filas activas. Las reglas sin definición se identifican por su ID y devuelven cuantificador y obligatoriedad nulos. Si solo queda el resumen, los contadores globales siguen disponibles y se preservan los textos que existan. Para listas de registros, selecciones y frecuencias se necesita la base de detalle. [Conversión de reglas y contadores](../../../lareferencia-core-lib/src/main/java/org/lareferencia/core/service/validation/ValidationStatsResult.java)
- **F6 · Captura de valores.** Los nuevos resúmenes conservan `occurrenceCaptureEnabled` por regla. Es verdadero cuando el diagnóstico detallado de la acción y la recogida de valores de la regla estaban activados, incluso si se procesaron cero registros. Falso indica captura desactivada. En históricos sin ese dato se devuelve nulo. Una lista vacía con captura desconocida no permite inferir su causa. Una ocurrencia sintética `no_occurrences_found` sigue siendo evidencia de cómo la regla evaluó un campo ausente. La UI podrá distinguir estos estados en la etapa 4. [Worker](../../../lareferencia-core-lib/src/main/java/org/lareferencia/core/worker/validation/ValidationWorker.java) · [DTO nativo](../../../lareferencia-lrharvester-app/src/main/java/org/lareferencia/backend/api/v5/ApiV5Dtos.java)
- **F10 · Fecha y procedencia.** SQLite guarda el datestamp OAI del registro. Al reconstruir una observación compatible, `validationDate` queda nulo porque no se registró una hora de validación por fila. Para representar un snapshot terminado, la fecha de referencia es su `endTime`, descrita como fin del snapshot. La proyección usa origen, prefijo, acrónimo, nombre de fuente e institución del bloque histórico de red cuando existe. Si falta ese bloque se usa la información disponible de la red para localizar y contextualizar el snapshot. `setSpec` permanece nulo en estas observaciones porque la tabla de validación carece de ese campo. [Estado del snapshot](../../../lareferencia-core-lib/src/main/java/org/lareferencia/core/metadata/SnapshotStoreSQLImpl.java)

## Pruebas automatizadas

Desde la raíz de plataforma:

```sh
mvn -Plareferencia -pl lareferencia-lrharvester-app -am -Dno-frontends \
  -Dtest=HistoricalValidationReportTest,ValidationStatisticsSQLiteReadTest,IncrementalValidationLifecycleTest,ApiV5DiagnosticsSQLiteTest,ApiV5DiagnosticsServiceTest,ApiV5DashboardCompatibilityControllerTest \
  -Dsurefire.failIfNoSpecifiedTests=false test
```
