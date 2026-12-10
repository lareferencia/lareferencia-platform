# Limpieza de metadatos huérfanos

## Componentes y responsabilidades

| Componente | Responsabilidad actual |
| --- | --- |
| `NetworkCleanWorker`, modo limpieza | Elimina catálogos y validaciones de snapshots antiguos, conserva el último válido y el último cosechado, y marca o elimina sus filas de snapshot. |
| `NetworkCleanWorker`, modo borrado completo | Recorre todos los snapshots y elimina la fila de la red. No constituye una transacción atómica sobre archivos, bases de datos e índices. |
| `MetadataOrphanCleanupWorker` | Escoge los snapshots protegidos y ejecuta la limpieza limitada del almacén compartido de metadatos de una red. |
| `MetadataOrphanAnalysisService` | Recoge hashes referenciados, construye un Bloom filter, recorre el almacén y prepara los candidatos antes de borrarlos. También sirve a la previsualización. |
| Repositorio de cosecha | Proporciona `original_metadata_hash` desde `catalog.db`. |
| Repositorio de validación | Proporciona `published_metadata_hash` desde `validation.db`. |
| `IMetadataStore` | Recorre y borra hashes en FS, SQLite o H2. |
| API y Admin UI | Ofrecen una previsualización y la ejecución de la acción configurable. No existe un plan persistido que vincule una previsualización con el borrado posterior. |

La acción de limpieza de huérfanos está deshabilitada por defecto mediante `enabledByDefault=false`. Esto reduce la exposición inicial, pero una vez habilitada su seguridad depende del código y del estado del almacenamiento.

## Flujo actual de huérfanos

```mermaid
flowchart TD
    A[Seleccionar último válido y último cosechado] --> B[Abrir todos los catálogos protegidos]
    B --> C[Leer referencias originales y publicadas]
    B -->|Error| X[Abortar antes de analizar o borrar]
    C -->|Error| X
    C --> D[Construir Bloom filter de referencias]
    D --> E[Recorrer hashes hasta maxMetadataEntries]
    E --> F[Retener hasta maxDeletes candidatos en memoria]
    E -->|Error de lectura| X
    F --> G[Cerrar el cursor del almacén]
    G --> H[Borrar candidatos uno a uno]
    H --> I[Informar resultado del lote]
```

El diagrama incluye la corrección local. Antes del cambio, la apertura explícita faltaba y la ausencia de conexiones podía parecer un catálogo vacío.

### Qué se conserva

Se incorporan los hashes originales de cosecha y los publicados por validación de los snapshots seleccionados. La selección habitual es el último snapshot válido y el último cosechado; si son el mismo, se protege una sola vez. No se excluyen referencias de registros eliminados cuando tienen hash: esto conserva más datos y no causa pérdida de referencias.

El Bloom filter usa una probabilidad objetivo de falso positivo del 1 %. Si se cargan todas las referencias correctamente, un falso positivo retiene un huérfano adicional; no elimina una referencia protegida. El incidente se origina en referencias no cargadas, no en esa probabilidad.

### Qué significa «huérfano» aquí

El criterio implementado es «hash no referenciado por los snapshots protegidos». Un hash utilizado exclusivamente por un snapshot histórico que todavía esté visible puede resultar candidato. Es necesario acordar si esos históricos deben seguir siendo recuperables y cómo se coordina la limpieza de snapshots con la limpieza de metadatos.

### Límites

- `maxMetadataEntries` limita el recorrido del almacén de hashes, no las lecturas previas de los catálogos protegidos.
- `maxDeletes` limita cuántos hashes candidatos se guardan para intentar borrarlos.
- `progressEvery` regula los mensajes del worker; el callback del servicio se invoca para cada hash y borrado.
- El código actual incrementa el contador antes de comprobar el límite. Por eso un límite de 5.000.000 puede informar `scanned=5000001`; el hash adicional no se clasifica ni se añade a borrados.
- `deleteLimitReached` es verdadero cuando se observan más candidatos que los que caben en el lote. No expresa por sí solo que la limpieza global haya terminado.

### Cancelación y concurrencia

`BaseWorker` expone `isCancellationRequested()` y `TaskManager` solicita cancelación e interrumpe el hilo. `MetadataOrphanCleanupWorker`, los bucles del servicio y `NetworkCleanWorker` no consultan esa señal. Una interrupción puede provocar un error de I/O, pero no constituye un punto de cancelación garantizado en los recorridos de FS.

Dentro de un mismo `TaskManager`, un contexto de red activo bloquea otro worker de ese contexto. Esta protección es útil, pero el servicio de análisis y el almacenamiento no adquieren un bloqueo compartido entre JVM, comandos externos o acceso directo. Tampoco se conserva un plan de borrado que pueda verificarse contra un cambio de snapshots entre preparación y ejecución.

### Diferencias entre almacenamientos

- **FS:** borra un `.xml.gz` por hash. No hay transacción de lote ni recuperación de los archivos desde el catálogo. El espacio se recupera al eliminar archivos, sujeto al filesystem y posibles descriptores abiertos.
- **SQLite por red:** usa una conexión cacheada por red y un `DELETE` por hash. El tamaño del archivo no tiene por qué reducirse tras los borrados; páginas libres pueden quedar para reutilización. No se ejecuta `VACUUM` en esta acción.
- **H2 por red:** también realiza borrados individuales y utiliza conexiones cacheadas. No debe inferirse espacio físico liberado a partir del contador `deleted`.
- El servicio ya separa la recolección de candidatos del borrado para cerrar el cursor de hashes antes de mutar la tabla. Ese diseño evita borrar mientras se itera el mismo cursor, pero no da atomicidad al lote.

## Controles antes del borrado

1. Antes de contar o recorrer metadatos, se abren los catálogos de cosecha y validación de **todos** los snapshots protegidos.
2. Se agregan lecturas requeridas a ambos repositorios. Si la conexión deja de estar disponible, lanzan un error en lugar de devolver un stream vacío.
3. Las referencias se leen completamente con estas APIs, tanto para estimar el filtro como para llenarlo.
4. La limpieza y la previsualización abortan si, tras leer todos los catálogos, el total de referencias originales y publicadas cargadas es cero.
5. Si falla la apertura o la lectura de cualquiera de los catálogos, no se llama al recorrido del almacén ni a `deleteMetadata`. Un error inesperado durante el recorrido del almacén también impide pasar a los borrados preparados.

Esto no promete rollback si falla un borrado después de que otros ya hayan ocurrido. Tampoco cambia todavía la política de retención ni añade cancelación cooperativa.

Si el último snapshot cosechado todavía no tiene una base de validación legible, la limpieza aborta de forma conservadora. Para permitir ese caso en el futuro habría que distinguir explícitamente «snapshot aún no validado» de «validación esperada pero inaccesible»; no debe deducirse del mero hecho de que falte el archivo.

## Archivos relevantes

- [Servicio de análisis y borrado](../lareferencia-core-lib/src/main/java/org/lareferencia/core/metadata/MetadataOrphanAnalysisService.java)
- [Worker de huérfanos](../lareferencia-core-lib/src/main/java/org/lareferencia/core/worker/management/MetadataOrphanCleanupWorker.java)
- [Cleaner de snapshots y redes](../lareferencia-core-lib/src/main/java/org/lareferencia/core/worker/management/NetworkCleanWorker.java)
- [Repositorio de cosecha](../lareferencia-core-lib/src/main/java/org/lareferencia/core/repository/catalog/OAIRecordCatalogRepository.java)
- [Repositorio de validación](../lareferencia-core-lib/src/main/java/org/lareferencia/core/repository/validation/RecordValidationRepository.java)
- [Configuración de acciones](../lareferencia-lrharvester-app/config/beans/cleaning.actions.xml)
- [Pruebas de la corrección](../lareferencia-core-lib/src/test/java/org/lareferencia/core/metadata/MetadataOrphanAnalysisServiceTest.java)
