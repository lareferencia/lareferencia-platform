# Limpieza de metadatos huérfanos

## Política de conservación por red

La plataforma protege el último snapshot válido y el último cosechado. Cuando ambos coinciden, protege un solo snapshot. Si la red carece de un snapshot válido, los dos workers omiten la limpieza y las vistas previas de Admin y Shell indican que falta esa referencia.

| Información | Qué conserva la limpieza |
| --- | --- |
| Historial de snapshots válidos en PostgreSQL | Fechas, duración y cantidades cosechadas, válidas y transformadas. La tabla, los gráficos y el comparador del Dashboard conservan estos datos. |
| Catálogos, resultados por registro y estadísticas de reglas | Se mantienen para los snapshots protegidos. El diagnóstico requiere que la validación esté disponible. |
| XML originales y procesados | Se conservan los hashes referenciados por cualquiera de los dos snapshots protegidos, incluidos los compartidos con versiones antiguas. |

Ejemplo con una red cuyo último snapshot válido es el 100 y cuya última cosecha es la 101. Se conservan ambos. Al validar correctamente la 101, esta puede ocupar ambos lugares. En la siguiente limpieza, el snapshot 100 conservará sus indicadores generales. Sus XML exclusivos podrán eliminarse.

## Ejecución manual en Harvester

La limpieza de XML huérfanos requiere una solicitud explícita para la fuente.
En un catálogo legacy nuevo empieza deshabilitada. Para usarla desde Admin,
habilita la acción global y la de la fuente. El cron y **Ejecutar flujo
programado ahora** la omiten. La limpieza de snapshots sigue siendo programable.

Al actualizar se conserva la habilitación existente. Harvester ignora las
programaciones antiguas de limpieza de XML y las muestra desactivadas en Admin
y al exportar XLSX. No hace falta una migración SQL. Si una planilla anterior
incluye esta acción, comprueba que tenga `scheduleEnabled: false` en `actionsJson`
antes de importarla. Los comandos de Shell conservan su comportamiento.

## Orden de operación

Las dos acciones se ejecutan por separado. Utiliza una ventana sin cosechas, validaciones ni otros procesos que escriban en la misma red. El gestor de tareas serializa los trabajos de una red dentro de su propia instancia. Un Shell externo u otra instancia puede trabajar en paralelo.

1. Ejecuta **Limpiar snapshots** (`NETWORK_CLEAN_ACTION`). Para cada snapshot antiguo, el worker elimina los datos locales de validación y el catálogo. Conserva los históricos válidos en PostgreSQL con `deleted=true`. Los intentos fallidos pueden eliminarse por completo.
2. Confirma que la acción finalizó correctamente. Si se detuvo o falló, revisa el último snapshot procesado antes de continuar.
3. En Admin o Shell, previsualiza la limpieza de metadatos. Comprueba el ID de red, los snapshots protegidos y la cantidad de candidatos. La previsualización recorre el almacén completo y no reserva un plan de borrado.
4. Si corresponde, ejecuta **Limpiar metadatos huérfanos** (`METADATA_ORPHAN_CLEANUP_ACTION`) o el comando de Shell con borrado explícito. Revisa los contadores y los límites alcanzados.

Cada ejecución vuelve a determinar los snapshots protegidos. Si se ejecuta primero la limpieza de XML, un diagnóstico antiguo aún visible puede perder el XML histórico, su descarga o el enlace «Ir al recurso». La pestaña XML lee la versión procesada y el enlace utiliza el original almacenado. OAI GetRecord consulta la versión actual del repositorio de origen.

La acción de eliminación completa de una red queda fuera de esta política.

## Comando de Shell

Usa el ID numérico de la red. El ejemplo utiliza la red ficticia 42. Para previsualizar, ejecuta en Shell

```text
clean-orphan-metadata --networkId 42
```

Para borrar un lote después de verificar la previsualización, ejecuta

```text
clean-orphan-metadata --networkId 42 --dryRun false
```

**Cambio de compatibilidad.** Actualiza los scripts que usan `--snapshotId` o argumentos posicionales. Identifica la red correspondiente antes de sustituirlos. Un ID de snapshot y un ID de red pueden tener el mismo valor y pertenecer a redes distintas. Omitir `--dryRun` equivale a `--dryRun true`. El comando solo actúa sobre el almacén XML.

## Controles y límites

- Core Lib comprueba la identidad de la red y de los snapshots seleccionados. Lee las referencias originales de `catalog.db` y las procesadas de `validation.db` antes de recorrer los XML. Si falta alguna base requerida, hay un error de lectura o se cargan cero referencias en total, el análisis se detiene. Si la última cosecha aún carece de validación, espera a que se complete.
- El filtro Bloom tiene una probabilidad objetivo de falso positivo del 1 %. Puede conservar algunos huérfanos. El servicio cierra el recorrido del almacén antes del primer borrado. Un fallo de lectura durante el recorrido descarta los candidatos reunidos.
- Shell limita cada borrado a 5.000.000 de hashes examinados y 1.000.000 de candidatos. El worker de Admin usa los mismos valores iniciales y admite configurar `maxMetadataEntries` y `maxDeletes`. `scanLimitReached` y `deleteLimitReached` indican si quedó parte del recorrido o de los candidatos fuera del lote. Un lote limitado no garantiza que el almacén esté limpio. El recorrido vuelve a empezar en cada ejecución.
- La cancelación de la limpieza de snapshots se comprueba entre snapshots. La de XML se comprueba durante las lecturas, al recorrer el almacén y antes de cada borrado. Un borrado en curso puede terminar. Los borrados previos a una cancelación o fallo permanecen efectuados.
- En el almacén de archivos se elimina un gzip por hash. SQLite y H2 pueden reutilizar el espacio internamente sin reducir el tamaño del archivo. Los contadores indican entradas, no bytes recuperados.

## Archivos relevantes

- [Selección común de snapshots](../lareferencia-core-lib/src/main/java/org/lareferencia/core/metadata/SnapshotRetention.java)
- [Comando de Shell](../lareferencia-shell/src/main/java/org/lareferencia/shell/commands/maintenance/MaintenanceCommands.java)
- [Servicio de análisis y borrado](../lareferencia-core-lib/src/main/java/org/lareferencia/core/metadata/MetadataOrphanAnalysisService.java)
- [Worker de huérfanos](../lareferencia-core-lib/src/main/java/org/lareferencia/core/worker/management/MetadataOrphanCleanupWorker.java)
- [Cleaner de snapshots y redes](../lareferencia-core-lib/src/main/java/org/lareferencia/core/worker/management/NetworkCleanWorker.java)
- [Repositorio de cosecha](../lareferencia-core-lib/src/main/java/org/lareferencia/core/repository/catalog/OAIRecordCatalogRepository.java)
- [Repositorio de validación](../lareferencia-core-lib/src/main/java/org/lareferencia/core/repository/validation/RecordValidationRepository.java)
- [Configuración de acciones](../lareferencia-lrharvester-app/config/beans/cleaning.actions.xml)
- [Pruebas de la corrección](../lareferencia-core-lib/src/test/java/org/lareferencia/core/metadata/MetadataOrphanAnalysisServiceTest.java)
