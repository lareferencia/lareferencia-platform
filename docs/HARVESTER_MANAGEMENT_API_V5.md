# API administrativa y operativa del Harvester v5

**Status:** current · **Last verified:** 2026-09-29

> **Actualización 2026-09-29:** Harvester sirve únicamente la SPA React y API v5. Las rutas anteriores no son una superficie pública soportada. La autenticación y autorización local se documentan en [`AUTHENTICATION.md`](AUTHENTICATION.md).
## Propósito

La API v5 es la superficie HTTP de la aplicación administrativa React. Su prefijo es `/api/v5` y no depende de controladores legacy ni de Spring Data REST. El código está en `lareferencia-lrharvester-app` bajo `org.lareferencia.backend.api.v5`.

La API usa los repositorios JPA, el sistema de diagnóstico y `NetworkActionkManager` internamente, pero nunca expone entidades JPA, enlaces HAL, proxies Hibernate ni el campo interno `jsonserialization`.

La superficie soportada es `/api/v5/**`. Las rutas fuera de v5 no forman parte del
contrato público de Harvester y la cadena de seguridad deniega rutas desconocidas.

### API de lectura del dashboard

La ruta separada `/api/v5/dashboard` ofrece las consultas de cosecha y validación del
dashboard v2 sin alterar los endpoints nativos de v5. Conserva los parámetros y
la estructura paginada de Spring Data (`content`, `totalElements`, `number`,
`size`); no utiliza el envoltorio `items` de la API v5 nativa. Requiere usuario humano
`ADMIN` o `DASHBOARD`; `READER` y tokens técnicos no acceden a esta superficie.

| Método | Ruta relativa a `/api/v5/dashboard` | Resultado |
|---|---|---|
| GET | `/networks/{networkId}/dark` | ARK asignados a la red, con `content` y `totalElements`. Paginación desde `page=0`, `size=25` por defecto, máximo 200. |
| GET | `/networks/{networkId}/dark/export.csv` | CSV de todos los resultados que cumplen los filtros aplicados. |
| GET | `/harvesting/source/list` | Redes autorizadas y paginadas. `search` busca por nombre o acrónimo y `id` recupera una selección anterior dentro de los permisos del usuario. |
| GET | `/harvesting/source/{acronym}` | Datos de una red. |
| GET | `/harvesting/source/{acronym}/history` | Cosechas validadas. `availableOnly=true` limita el selector a las que conservan diagnóstico. |
| GET | `/harvesting/source/{acronym}/history/{startDate}/{endDate}` | Historial válido entre fechas. |
| GET | `/harvesting/source/{acronym}/harvest/{snapshotId}` | Una cosecha validada de la red, con límites opcionales `from` y `to` inclusivos sobre la fecha de finalización. Una cosecha eliminada sigue disponible para comparar los totales históricos. |
| GET | `/harvesting/source/{acronym}/lkg` | Último snapshot válido. |
| GET | `/validation/source/{acronym}/{snapshotId}` | Resumen de validación. |
| GET | `/validation/source/stats/{acronym}/{snapshotId}/query` | Observaciones con `filters`, `pageNumber`, `pageSize`. |
| GET | `/validation/source/{acronym}/{snapshotId}/records` | Registros con filtros v2 (`is_valid`, `is_transformed`, `valid_rules`, `invalid_rules`, `oai_identifier`). |
| GET | `/validation/source/{acronym}/{snapshotId}/frequencies/{ruleId}/{group}` | Una página de valores del grupo `valid` o `invalid`. Devuelve `content`, `totalElements` (valores distintos) y `totalOccurrences` (suma del grupo). Acepta `pageNumber` desde cero y `pageSize` (10 por defecto). |
| GET | `/validation/source/{acronym}/{snapshotId}/valid_occrs/{ruleId}` | Ocurrencias válidas por regla. |
| GET | `/validation/source/{acronym}/{snapshotId}/invalid_occrs/{ruleId}` | Ocurrencias inválidas por regla. |
| GET | `/validation/source/{acronym}/{snapshotId}/metadata?identifier={idOai}` | XML histórico publicado, en JSON `{"xml":"…"}`. |

Ambas consultas dARK requieren permiso sobre la red y seleccionan por `source_network_id`. Admiten `q` (parte literal del ARK o identificador OAI), `state` (RESERVED, DRAFT, UPDATE, PUBLISHED, TOMBSTONE o ERROR), `from` y `to` (días UTC inclusivos sobre la última actualización, formato YYYY-MM-DD). Listan primero las actualizaciones más recientes y desempatan por ARK. El CSV para consumidores usa UTF-8 sin BOM, coma como separador y la cabecera exacta `oai_identifier,dark`. Cada fila contiene el identificador OAI y el ARK asignado. La descarga incluye todas las coincidencias sin límite de filas.

El resumen, los registros y las frecuencias aceptan los mismos filtros opcionales. `valid_rules` e `invalid_rules` admiten parámetros repetidos. Los criterios se combinan por intersección. `oai_identifier` busca por contenido. Las frecuencias cuentan cada ocurrencia de los registros seleccionados y abarcan todas las páginas. Sin filtros se obtiene el informe global.

Las rutas de diagnóstico devuelven 404 para snapshots eliminados. El detalle de frecuencias ordena por cantidad descendente y luego por valor. Las rutas `valid_occrs` e `invalid_occrs` devuelven el grupo completo para CSV.

El XML requiere sesión, acceso a la red propietaria y coincidencia exacta del identificador activo en el snapshot. El servidor resuelve el hash publicado en ese snapshot y lee el archivo histórico de la red. Un identificador omitido o vacío devuelve 400. Una sesión ausente devuelve 401, una red sin permiso devuelve 403 y un acrónimo distinto del propietario de un snapshot autorizado devuelve 404. También devuelve 404 si el snapshot fue eliminado o falta el registro o su XML.

No se reproducen los endpoints de broker, usuarios/Keycloak ni la autenticación
de v2. Tampoco se habilita la ruta antigua `/api/v2`.

## Diseño

```mermaid
flowchart LR
    Client[Aplicación administrativa nueva] --> V5[Controladores /api/v5]
    V5 --> DTO[DTOs y Problem Details]
    V5 --> Services[Servicios de aplicación v5]
    Services --> JPA[Repositorios JPA internos]
    Services --> Stats[Estadísticas y logs]
    Services --> Actions[NetworkActionkManager]
    Actions --> Legacy[Motor legacy / TaskManager]
    Actions --> Flowable[Motor Flowable]
```

Los motores de workflow no fueron modificados. Esto implica que una respuesta de comando confirma que la API remitió una solicitud al motor, no que el pipeline haya finalizado. El motor legacy no dispone de una identidad por envío individual; sus estados se reportan por contexto de red.

## Recursos y contrato

Todas las respuestas son JSON normal. Las colecciones paginadas usan el mismo envoltorio:

```json
{
  "items": [],
  "page": 0,
  "size": 25,
  "totalElements": 0,
  "totalPages": 0
}
```

`page` empieza en cero. El tamaño permitido es de 1 a 200.

### Redes

| Método | Ruta | Descripción |
|---|---|---|
| GET | `/api/v5/networks` | Lista paginada. |
| GET | `/api/v5/network-tags` | Etiquetas distintas de las redes autorizadas, ordenadas. |
| POST | `/api/v5/networks` | Crea una red y sus vínculos. |
| GET | `/api/v5/networks/{id}` | Obtiene una red. |
| PUT | `/api/v5/networks/{id}` | Reemplaza toda la configuración. |
| PATCH | `/api/v5/networks/{id}` | Aplica JSON Merge Patch. |
| DELETE | `/api/v5/networks/{id}` | Envía la eliminación al worker existente. |
| GET | `/api/v5/networks/{id}/snapshots` | Lista snapshots de la red. |
| GET | `/api/v5/networks/{id}/snapshots/latest?status=valid` | Obtiene el último snapshot válido. |
| GET | `/api/v5/networks/{id}/runtime` | Estado de procesos de la red. |
| POST | `/api/v5/networks/{id}/commands` | Ejecuta una acción operativa. |

Para el dashboard de la nueva aplicación se incorporó una proyección agregada que evita que el cliente consulte por separado configuración, snapshots y runtime para cada fila:

```text
GET /api/v5/network-summaries?page=0&size=25&sort=name,asc
```

Admite `q`, `acronym`, `name`, `institutionName`, `published`, `snapshotStatus` e `indexStatus`. Cada elemento contiene el último snapshot, el identificador y fecha del último snapshot válido y los conteos/listas de procesos en ejecución, cola y agenda.

### Filtros y orden operativo de fuentes

`GET /api/v5/network-summaries` aplica todos los filtros y el orden en PostgreSQL
antes de paginar, conservando la restricción de redes autorizadas. Los conteos
usan los mismos filtros. No necesita columnas ni tablas nuevas.

| Parámetro | Valores y significado |
|---|---|
| `harvestState` (repetible) | `valid`, `error`, `running`, `stopped`, `finished`, `none`; también estados exactos de `SnapshotStatus`. Valores de esta categoría se combinan con OR. |
| `indexState` (repetible) | `INDEXED`, `FAILED`, `UNKNOWN`; OR dentro de la categoría. `UNKNOWN` incluye fuentes sin snapshot o sin resultado del indexador seleccionado. |
| `validHarvest` | `latest` (la última es válida), `previous` (hay una válida anterior), `none` (ninguna válida), `any` (hay alguna válida). |
| `indexer` | Nombre del bean. El filtro y el orden por indexación consultan esa entrada en el JSON del último snapshot; si falta, es `UNKNOWN`. Sin este parámetro se usa el resumen legacy. |
| `failuresOnly` | `true`: fallo de cosecha OR fallo global de indexación, incluyendo el estado legacy de error de indexación. Se combina con los demás filtros mediante AND. |
| `sort` | `campo,asc` o `campo,desc`. Campos: `acronym`, `tags`, `latestSnapshot`, `lastValidSnapshot`, `snapshotStatus`, `indexStatus`, `attention`, `id`, `name`, `institutionName`, `published`. |

Las categorías distintas se combinan mediante AND. `snapshotStatus` e `indexStatus`
siguen disponibles como filtros exactos por compatibilidad.

El último snapshot y el último válido se seleccionan entre los no eliminados,
por `startTime` descendente y luego ID descendente. Las fechas de ordenación usan
la finalización, o el inicio cuando no hay finalización. Los desempates de fuentes
usan acrónimo e ID; las fechas y etiquetas ausentes quedan al final en ambas direcciones.
Las etiquetas se comparan como una lista ordenada alfabéticamente.

`indexStatus,asc` ordena fallos, sin resultado y OK. `attention,asc` prioriza:
error de cosecha sin válida, error con válida anterior, fallo global de indexación,
cosecha detenida, sin válida y resto. `snapshotStatus,asc` agrupa estados con orden
explícito: errores de cosecha e indexación legacy, detenida, reintentando, cosechando,
indexando, esperando, desconocido, finalizado sin validar, sin cambios, validado,
indexación finalizada legacy y sin snapshots. `desc` invierte cada prioridad.

`GET /api/v5/network-indexers` devuelve los beans indexadores registrados y las claves
persistidas en snapshots de las redes autorizadas, ordenados y sin duplicados.

```text
GET /api/v5/network-summaries?harvestState=error&validHarvest=previous&sort=attention,asc
GET /api/v5/network-summaries?indexer=xoaiIndexerWorker&indexState=FAILED&sort=indexStatus,asc
GET /api/v5/network-summaries?failuresOnly=true&sort=attention,asc
GET /api/v5/network-indexers
```

La interfaz agrupa los controles en «Filtrar y ordenar», con criterios avanzados
plegables, etiquetas removibles y accesos «Con fallos» y «Atención requerida».
La URL conserva todos los criterios; cambiarlos restablece la página y la selección
operativa. La columna de indexación sigue mostrando el resumen global del último
snapshot, aunque el filtro consulte un indexador concreto.

Las redes y los resúmenes incluyen `tags`, un array de strings (vacío para redes sin etiquetas).
`GET /networks` y `GET /network-summaries` aceptan el parámetro repetible `tag` y
`tagMode=all|any` (predeterminado `all`). La pertenencia es exacta, se normalizan espacios,
Unicode NFC y mayúsculas/minúsculas, y el filtro se aplica en base de datos antes de paginar.
Los conteos usan los mismos filtros y permisos que los resultados. En los resúmenes los tags
se combinan mediante AND con búsqueda, publicación y estado de snapshots.

```text
GET /api/v5/network-summaries?tag=proyecto:piloto&tag=pais:ar&tagMode=all
GET /api/v5/networks?tag=proyecto:piloto&tag=tipo:universidad&tagMode=any
GET /api/v5/network-tags
```

Los tags son clasificación de networks, independiente de los sets OAI-PMH y los perfiles de
atributos. No conceden permisos ni modifican cosecha, snapshots o índices. Se permiten hasta
50 valores por solicitud, de 1 a 100 caracteres, sin caracteres de control; los duplicados se
eliminan. Un tag inválido o `tagMode` desconocido devuelve `400 NETWORK_TAGS_INVALID`.
Solo ADMIN puede modificar la configuración. Por compatibilidad, `PUT` o `PATCH` con `tags`
omitido o `null` conserva las etiquetas existentes; `tags: []` las elimina explícitamente.
En creación, la omisión produce una colección vacía. Se conserva la restricción existente
que impide reemplazar configuración mientras la network tiene tareas activas o en cola.

El intercambio XLSX incorpora la columna opcional `tagsJson`, con un array JSON de strings.
Las planillas anteriores sin esa columna conservan los tags al actualizar. Una celda vacía
o `[]` en una columna presente los elimina. La exportación incluye los tags y mantiene su
alcance actual: todas las fuentes, independientemente del filtro visible en la UI.

Si una acción exclusivamente manual tiene `scheduleEnabled: true` en la columna
`actionsJson`, la validación del XLSX identifica la fila, el acrónimo y la acción.
Cambia ese valor a `false` y vuelve a validar. La importación comprueba todo el
archivo antes de guardar y devuelve `422 NETWORK_IMPORT_INVALID` si hay filas inválidas.

La [limpieza de metadatos huérfanos](METADATA_CLEANUP.md) requiere `RUN_ACTION`
con `METADATA_ORPHAN_CLEANUP_ACTION` habilitada globalmente y para la fuente.
El cron y `RUN_ENABLED_ACTIONS` la omiten. La API devuelve `scheduleEnabled: false`
aunque exista una programación antigua y rechaza activarla con `ACTION_MANUAL_ONLY`.
La acción de limpieza de snapshots (`NETWORK_CLEAN_ACTION`) sigue siendo programable.

La persistencia usa `network_tag(network_id, tag)`, clave primaria compuesta, índice
`(tag, network_id)` y borrado en cascada. Antes de ejecutar este código debe aplicarse la
migración Flyway `V5.0.0.16__Network_tags.sql` mediante el mecanismo del módulo shell;
el harvester mantiene `ddl-auto=none`. Las instalaciones existentes parten sin tags.
La carga de colecciones usa batches para evitar una consulta adicional por cada fila.

La UI permite edición con autocompletado, coincidencia Todas/Cualquiera y filtros persistidos
en la URL. Las etiquetas no se muestran en las filas del inventario para conservar espacio. Cambiar los filtros reinicia la página y limpia la selección.
Las acciones por lote siguen limitadas a las filas visibles seleccionadas.

Ejemplo de creación o reemplazo:

```json
{
  "acronym": "NETWORK",
  "name": "Repository",
  "institutionName": "Institution",
  "institutionAcronym": "INST",
  "published": true,
  "originUrl": "https://example.org/oai",
  "metadataPrefix": "oai_dc",
  "metadataStoreSchema": "xoai",
  "sets": [],
  "attributes": {},
  "properties": {},
  "scheduleCronExpression": "0 0 2 * * *",
  "prevalidatorId": 1,
  "validatorId": 2,
  "transformerId": 3,
  "secondaryTransformerId": null
}
```

La API valida que la URL sea absoluta, que el cron sea válido, que el acrónimo no esté repetido y que cada relación exista. Al editar una fuente, cambiar o quitar el cron actualiza la programación después de confirmar la transacción.

En el motor `legacy`, al crear una fuente con `POST /api/v5/networks` o mediante la
importación XLSX de la API, Harvester registra el horario después de confirmar la
transacción. La primera ejecución corresponde a la próxima fecha del cron. Por ejemplo,
`0 0 2 * * *` programa la fuente para las próximas 02:00. Si `scheduleCronExpression`
se omite, es `null` o está en blanco, la fuente queda sin horario.

En una importación XLSX, el registro espera a que se guarden todas las filas y sus
políticas de `actionsJson`. Si se revierte la transacción, no se registra ninguna
tarea del archivo. Flowable conserva su comportamiento anterior.

Al reiniciar, Harvester inicializa las políticas que faltan para el motor activo.
Conserva las opciones guardadas por fuente, su programación y el último editor.
En cada política, `configuration` contiene los valores propios de la fuente y
`effectiveConfiguration` incluye los valores globales heredados. Para heredar una
opción, omitir su clave en `configuration` al reemplazar la política y conservar
las demás opciones propias. Un `false` explícito prevalece sobre un `true` global.
Los valores copiados en arranques anteriores se mantienen.
[Ejemplo de herencia](WORKFLOW_ACTIONS.md#source-policies-on-restart).

La eliminación requiere `ROLE_ADMIN`, que no haya tareas en ejecución o cola y el encabezado:

```text
X-Confirm-Network-Deletion: NETWORK
```

La eliminación devuelve `202 Accepted`, invoca `NETWORK_DELETE_ACTION` y queda sujeta a la ejecución asíncrona del worker ya configurado.

### Intercambio XLSX de fuentes

Admin y los comandos `networks-table-dump` y `networks-table-update` de Shell
comparten la hoja `Fuentes` de 21 columnas. Ambos identifican cada fuente por
`acronym`. El valor `sourceId` es informativo. Cambiar el acrónimo al importar en
modo `UPSERT` puede crear otra fuente.

| Método | Ruta | Resultado |
|---|---|---|
| GET | `/api/v5/network-transfers/export.xlsx` | Exporta todas las fuentes y las políticas guardadas del motor activo. |
| POST | `/api/v5/network-transfers/import/validate` | Devuelve las operaciones y los errores por fila sin guardar. |
| POST | `/api/v5/network-transfers/import` | Valida y aplica la planilla en una transacción. |

Las tres operaciones requieren el rol `ADMIN`. Los POST reciben `file` como
multipart y el parámetro `mode` admite `UPSERT` (predeterminado), `CREATE_ONLY` o
`UPDATE_ONLY`. Shell usa `UPSERT`. El límite de entrada es de 10 MiB y 10 000 filas
de datos. Las columnas obligatorias son `acronym`, `name`, `institutionName` y
`originUrl`. Para actualizar, partir de una exportación completa. Omitir otros
campos básicos puede restablecerlos a sus valores predeterminados.

| Campo | Comportamiento al importar |
|---|---|
| `published` | Vacío o ausente significa `false`. Solo se aceptan `true` y `false`, sin distinguir mayúsculas. |
| `metadataPrefix`, `metadataStoreSchema` | Vacíos se completan con `oai_dc` y `xoai`, respectivamente. |
| `attributeProfile` | Se resuelve por identificador o clase instalada. Si está vacío, se valida la referencia de `attributesJson`. |
| `actionsJson` | Se reemplazan las políticas enumeradas. Las omitidas se conservan. Se comprueban las claves, las restricciones de programación y la configuración contra el catálogo del motor de destino. |
| `tagsJson` | Sin columna se conservan las etiquetas. Una celda vacía o `[]` las elimina. |
| `resourceLinkXpathsJson` | Con columna se reemplazan los XPath. Si falta, se conservan salvo los formatos que especifiquen los atributos históricos. |

Las planillas anteriores de Shell de 19 columnas siguen siendo válidas. Carecen
de `actionsJson` y `tagsJson`, por lo que no pueden reproducir esas decisiones
al crear fuentes. Revisar la programación antes de activar la cosecha. El XLSX
no instala perfiles, validadores, transformadores ni acciones globales. Las
referencias deben existir en destino. Usar el mismo motor en ambos extremos
porque `actionsJson` identifica las acciones por clave y no incluye el motor.

La API comprueba las tareas activas y en cola al actualizar y gestiona la
reprogramación al confirmar la transacción. Shell opera directamente sobre
la base. Para trabajar sin Harvester, consultar la [guía de Shell](../lareferencia-shell/README.md#source-spreadsheets).

### Validadores, transformadores y reglas

| Recurso | Operaciones |
|---|---|
| `/api/v5/validators` | Lista y crea validadores; `GET`, `PUT` y `PATCH` sobre `/{id}` consultan o modifican el agregado completo. |
| `/api/v5/validators/{id}/clone` | Crea una copia con sus reglas. |
| `/api/v5/validators/{id}/usage` | Expone las redes y relaciones que impiden borrarlo. |
| `/api/v5/validators/{id}/rules` | Lista o crea reglas de validación. |
| `/api/v5/validators/{id}/rules/{ruleId}` | Actualiza o elimina una regla. |
| `/api/v5/validators/{id}/rules/copies` | POST con `{"rules": [...]}`. Crea copias independientes de los borradores sin ID en una transacción. |
| `/api/v5/validators/{id}/rules/delete` | POST con `{"ruleIds": [...]}`. Elimina la selección en una transacción y exige que todas las reglas pertenezcan al perfil. |
| `/api/v5/validators/{id}/rules/order` | Reordena las reglas del validador. |
| `/api/v5/transformers` | Operaciones equivalentes para transformadores, incluido `PATCH /{id}`. |
| `/api/v5/transformers/{id}/usage` | Expone las redes y relaciones que impiden borrarlo. |
| `/api/v5/transformers/{id}/rules` | Lista o crea reglas de transformación. |
| `/api/v5/transformers/{id}/rules/{ruleId}` | Actualiza o elimina una regla. |
| `/api/v5/transformers/{id}/rules/copies` | POST con `{"rules": [...]}`. Crea copias independientes de los borradores sin ID en una transacción. Las transformaciones se añaden al final en el orden recibido. |
| `/api/v5/transformers/{id}/rules/delete` | POST con `{"ruleIds": [...]}`. Elimina la selección en una transacción y exige que todas las reglas pertenezcan al perfil. |
| `/api/v5/transformers/{id}/rules/order` | Recalcula `runOrder` de reglas de transformación. |

No se puede eliminar un validador o transformador que esté vinculado a alguna red; la API responde `409 Conflict`.

Las reglas usan un contrato explícito:

```json
{
  "typeId": "validator--regex-field-content-validator-rule",
  "className": "org.lareferencia.core.worker.validation.validator.RegexFieldContentValidatorRule",
  "name": "Título obligatorio",
  "description": "Comprueba la existencia del campo título",
  "mandatory": true,
  "quantifier": "ONE_OR_MORE",
  "runOrder": 0,
  "configuration": {
    "fieldName": "title"
  }
}
```

Se acepta `typeId` o `className`; si llegan ambos deben resolver al mismo tipo. `typeId` es la opción recomendada. En un reemplazo de agregado, las reglas existentes incluyen su `id`: la API conserva esas identidades y elimina únicamente las que ya no se envían. En altas individuales no se acepta `id`, y en una actualización individual, si se envía, debe coincidir con el identificador de la ruta. La API genera y valida internamente la serialización que el motor actual requiere.

El catálogo se obtiene desde:

- `GET /api/v5/rule-types?kind=validator|transformer&locale=es`
- `GET /api/v5/rule-types/{typeId}`
- `POST /api/v5/rule-types/{typeId}/validate`

El último endpoint comprueba una `configuration` sin persistir cambios. Cada entrada contiene nombre, clase, identificador y JSON Schema generado a partir de las implementaciones de regla instaladas. También publica `help` y `uiSchema`: una representación neutral de la ayuda, orden y widgets del formulario legacy, apta para renderizadores JSON Schema modernos como RJSF. No expone la definición específica de Angular Schema Form.

El catálogo incluye dos objetos adicionales por tipo de regla.

| Objeto | Cómo lo usa el editor |
|---|---|
| `guide` | `task` clasifica la regla, `example` describe su uso en el idioma solicitado y `xoaiField` ofrece un ejemplo de campo. |
| `capabilities` | `occurrenceSelector` habilita generar XPath desde XOAI y probar la selección, `xpathAssertion` habilita la comprobación y su condición opcional, `individualValues` indica que cada entrada representa un valor, y `fixedQuantifier` identifica un cuantificador fijo si corresponde. |

Las extensiones declaran su categoría y documentación en `@ValidatorRuleMeta`. La core reconoce los contratos `XPathSelectedRule` e `IValidatorFieldContentRule` incluso cuando se heredan. El formulario obtiene los campos y sus valores iniciales de `@SchemaProperty`. Para probar el borrador se envían el `typeId` descubierto y la configuración actual del formulario.

#### Regla de validación XPath

`validator--xpath-validator-rule` evalúa XPath 1.0 sobre el documento XML de metadatos. La condición opcional `applyWhen` debe devolver un booleano. Si se omite, la regla se aplica a todos los registros. Si da falso, el resultado es **No aplica** y se omite la expresión principal, incluso para una regla obligatoria.

| `configuration.mode` | `configuration.expression` | Criterio de cumplimiento |
|---|---|---|
| `BOOLEAN` (predeterminado) | Una expresión booleana, por ejemplo `boolean(//xoai:field[@name='value'])`. | La expresión da verdadero. |
| `NODE_COUNT` | Una selección de nodos. | El número de nodos cumple el `quantifier` de la regla. Se admite `ONE_ONLY` (uno), `ONE_OR_MORE` (al menos uno) o `ZERO_ONLY` (ninguno). |

En el editor, **Qué debe cumplirse** permite exigir al menos una coincidencia, exactamente una, ninguna o que una expresión sea verdadera. Según la opción, **Qué nodos buscar** o **Condición que debe cumplirse** muestra un ejemplo XPath para XOAI. En **A qué registros se aplica** se puede elegir entre todos los registros y solo los que cumplan la condición `applyWhen`. Al probar un recuento, el panel muestra cuántas coincidencias encontró y cuántas exigía la regla.

Ejemplo de cuerpo para `POST /api/v5/validators/{id}/rules`. Este perfil XOAI identifica los libros mediante el valor `info:eu-repo/semantics/book` en `dc.type`, los autores mediante `dc.creator` y los editores mediante `dc.contributor.editor`. La unión `|` reúne los valores de autor y editor, y el predicado `normalize-space(.) != ''` descarta los vacíos. Basta con que quede un valor en cualquiera de los dos campos.

```json
{
  "typeId": "validator--xpath-validator-rule",
  "name": "Los libros deben tener autor o editor",
  "mandatory": true,
  "quantifier": "ONE_OR_MORE",
  "configuration": {
    "applyWhen": "boolean(/xoai:metadata/xoai:element[@name='dc']/xoai:element[@name='type']//xoai:field[@name='value' and normalize-space(.)='info:eu-repo/semantics/book'])",
    "mode": "NODE_COUNT",
    "expression": "/xoai:metadata/xoai:element[@name='dc']/xoai:element[@name='creator']//xoai:field[@name='value' and normalize-space(.) != ''] | /xoai:metadata/xoai:element[@name='dc']/xoai:element[@name='contributor']/xoai:element[@name='editor']//xoai:field[@name='value' and normalize-space(.) != '']"
  }
}
```

El prefijo predefinido `xoai` corresponde a `http://www.lyncode.com/xoai` y funciona también cuando el XML declara ese espacio de nombres como predeterminado. Para otro vocabulario se puede añadir a `configuration` un mapa como `"namespaces": {"mods": "http://www.loc.gov/mods/v3"}` y usar ese prefijo en ambas expresiones. Una expresión inválida o un resultado del tipo equivocado produce HTTP 422 al probar o guardar el borrador. El cuerpo del error identifica `field` y `code`.

#### Selectores de ocurrencias XPath

Al generar un XPath desde un campo XOAI, `dc.title` incluye valores directos y descendientes, `dc.title:value` solo los directos y `dc.title.*` solo los descendientes. El editor conserva las expresiones XPath ya guardadas. Antes de regenerarlas, revisá el [alcance de la selección y sus efectos en las transformaciones](VALIDACION_COMPATIBILIDAD.md#selección-de-valores-xoai).

Los tipos nuevos son `validator--content-length-validator-rule-xpath`, `validator--regex-content-validator-rule-xpath`, `transformer--remove-duplicate-occurrences-rule-xpath` y `transformer--remove-empty-occurrences-rule-xpath`. La API sigue aceptando los identificadores anteriores terminados en `-v5` y los nombres de clase terminados en `RuleV5` en los perfiles guardados o exportados. El selector se guarda en `configuration.expression` y los prefijos personalizados en `configuration.namespaces`. Los validadores admiten los mismos límites de longitud o patrón y cuantificadores que sus equivalentes de campo.

Con `validator--controlled-value-validator-rule-xpath`, indicá los términos admitidos en `configuration.controlledValues`. Cada valor seleccionado se compara de forma exacta y el cuantificador determina el resultado. Con `transformer--remove-all-but-first-occurrences-rule-xpath`, se conserva el primer valor de toda la selección en orden documental y se eliminan los siguientes. Ambas reglas omiten los elementos sin contenido, igual que sus equivalentes de campo XOAI.

En **Selector de ocurrencias (XPath)** se puede escribir una expresión o usar **Generar XPath desde campo XOAI**, por ejemplo con `dc.title.*`. Cada vez que el campo XOAI es válido, el selector muestra automáticamente el XPath generado. Podés editarlo directamente antes de probar la regla. Seleccioná elementos de valor sin elementos hijos. **Ver coincidencias** muestra el total de elementos seleccionados, incluidos los vacíos, y hasta diez valores de muestra. La limpieza de vacías considera también los elementos que contienen únicamente espacios. La deduplicación conserva la primera aparición de cada valor en orden documental.

### Probar una regla en un registro cosechado

Los dos editores usan los siguientes endpoints con el rol `ADMIN`.

| Método | Ruta relativa a `/api/v5/rule-samples` | Resultado |
|---|---|---|
| GET | `/networks` | Repositorios con cosechas disponibles. |
| GET | `/networks/{id}/snapshots` | Cosechas del repositorio. |
| GET | `/snapshots/{id}/record` | Primer registro activo o coincidencia exacta con `identifier`. Con `version=ORIGINAL` o `PUBLISHED`, incluye el XML y su `hash`. |
| POST | `/snapshots/{id}/preview` | Ejecuta el borrador sobre la versión elegida en memoria. |
| POST | `/snapshots/{id}/preview-selection` | Recibe `identifier`, `version`, `hash`, `expression` y el mapa opcional `namespaces`. Devuelve `count` y `sample` sobre el XML cargado. |
| POST | `/snapshots/{id}/preview-condition` | Evalúa únicamente la condición XPath de aplicabilidad sobre la versión cargada. Devuelve `{"applies": true}` o `{"applies": false}`. |

Para probar una regla se envían `identifier`, `version` y `hash` de la muestra cargada, junto con `typeId`, `configuration` y, para validadores, `quantifier` y `mandatory`. El validador devuelve `applicable`, `valid` y `occurrences` para esa regla. Cada ocurrencia conserva su `receivedValue`. Los mensajes generados por el motor incluyen además un código opcional `diagnostic` que permite traducirlos. El transformador devuelve `xml`, `xmlChanged` y el `identifier` resultante. Cada ejecución parte del XML almacenado. Si cambió su hash desde la carga, la API devuelve HTTP 409 y el editor permite recargar la muestra.

La respuesta XPath añade `xpath.condition` (nulo si se omitió `applyWhen`) y el resultado del modo elegido, `xpath.booleanValue` o `xpath.nodeCount`. En modo `NODE_COUNT`, `xpath.sample` muestra hasta diez valores seleccionados. Por ejemplo, al probar la regla anterior con un libro que tiene una editora, la respuesta es la siguiente.

```json
{
  "valid": true,
  "applicable": true,
  "occurrences": [],
  "xpath": {"condition": true, "booleanValue": null, "nodeCount": 1, "sample": ["Ana Costa"]}
}
```

En un libro sin autor ni editor, `applicable` sigue siendo verdadero, `valid` es falso y `nodeCount` vale cero. En otro tipo de registro, `applicable` es falso, la condición da falso, ambos campos de resultado son nulos y la muestra está vacía. Los clientes deben leer primero `applicable` para mostrar **No aplica**. En ese caso, `valid` conserva el valor neutro `true` por compatibilidad.

#### Probar solo la condición

En el editor de validadores, **Probar solo la condición** permite saber si el registro seleccionado entra en el alcance de una regla XPath. Se puede usar con el borrador sin guardar y la expresión principal aún vacía. `POST /api/v5/rule-samples/snapshots/{id}/preview-condition` recibe `identifier`, `version` y `hash` de la muestra cargada, el XPath booleano `applyWhen` y, opcionalmente, el mapa `namespaces`. Solo se evalúa `applyWhen`. Un resultado verdadero indica que corresponde evaluar la regla completa.

Sustituí el identificador y el hash por los devueltos al cargar el XML original del snapshot seleccionado.

```json
{
  "identifier": "<identificador OAI-PMH>",
  "version": "ORIGINAL",
  "hash": "<hash de la muestra>",
  "applyWhen": "boolean(/xoai:metadata/xoai:element[@name='dc']/xoai:element[@name='type']//xoai:field[@name='value' and normalize-space(.)='info:eu-repo/semantics/book'])"
}
```

Para un libro, la respuesta es `{"applies": true}`. Para obtener el resultado de la comprobación de autor o editor, se usa **Validar este XML**. Para otro tipo de registro, la condición de libros devuelve `{"applies": false}`.

Si falta `applyWhen` o contiene solo espacios, el endpoint devuelve HTTP 422 con el código `XPATH_CONDITION_REQUIRED`. Un XPath inválido o de tipo incorrecto también devuelve HTTP 422. Si el hash de la muestra cambió, el endpoint devuelve HTTP 409 y se debe volver a cargar el XML.

### Snapshots, logs y diagnóstico

Los snapshots son solo de lectura: los crea el workflow de cosecha.

| Método | Ruta |
|---|---|
| GET | `/api/v5/snapshots/{id}` |
| GET | `/api/v5/snapshots/{snapshotId}/logs` |
| GET/POST | `/api/v5/snapshots/{snapshotId}/diagnostics/summary` y `/summary/query` |
| GET/POST | `/api/v5/snapshots/{snapshotId}/diagnostics/records` y `/records/query` |
| GET/POST | `/api/v5/snapshots/{snapshotId}/diagnostics/rules/{ruleId}/occurrences` y `/occurrences/query` |
| GET | `/api/v5/snapshots/{snapshotId}/diagnostics/records/metadata?identifier=...` |

Las variantes `POST .../query` aceptan filtros tipados y los traducen al formato que utiliza internamente `IValidationStatisticsService`. El formato interno no se expone:

```json
{
  "filters": [
    { "field": "IDENTIFIER", "operator": "CONTAINS", "value": "oai:test" },
    { "field": "VALID", "operator": "EQ", "value": true },
    { "field": "RULE_INVALID", "operator": "EQ", "value": 42 }
  ],
  "page": 0,
  "size": 25
}
```

Los campos disponibles en esta iteración son `IDENTIFIER`, `VALID`, `TRANSFORMED`, `RULE_VALID` y `RULE_INVALID`. Summary, records y occurrences poseen DTOs explícitos en OpenAPI; ya no se publican como un `JsonNode` opaco. La variante de metadata devuelve `application/xml`.

Para `IDENTIFIER`, `EQ` (predeterminado) compara el valor completo y distingue mayúsculas. `CONTAINS` busca una subcadena literal con la comparación de mayúsculas ASCII de SQLite LIKE. Los filtros se combinan con AND sobre registros activos. Las frecuencias cuentan los valores de esos registros y pueden incluir varios valores por registro.

Las reglas del resumen corresponden al snapshot consultado. El campo nullable
`occurrenceCaptureEnabled` indica la política efectiva de captura por regla en
las nuevas validaciones. Un valor nulo identifica evidencia histórica insuficiente.
Los antiguos snapshots sin definición archivada pueden devolver una etiqueta
numérica y metadatos de regla nulos. [Semántica y pruebas históricas](archive/verification/DASHBOARD_ETAPA_2_EVIDENCIAS.md).

El diagnóstico de cada registro incluye las reglas con resultado **No aplica** en `notApplicableRuleIds` (API de administración) o `notApplicableRulesID` (API del dashboard). Una regla omitida deja intacta la validez del registro. Se excluye de los recuentos de cumplimiento e incumplimiento por regla, de los filtros `RULE_VALID` y `RULE_INVALID` para esa regla y de las ocurrencias.

### Identidad y perfiles de atributos

- `GET /api/v5/me` devuelve usuario, roles normalizados, IDs de redes legibles y si la identidad es una cuenta técnica.
- Login web: `GET /api/v5/auth/csrf`, `POST /api/v5/auth/login`, `POST /api/v5/auth/logout`.
- Administración de usuarios, cuentas técnicas y tokens: ver [Autenticación y autorización](AUTHENTICATION.md).
- `GET /api/v5/attribute-profiles` lista los perfiles instalados.
- `GET /api/v5/attribute-profiles/{typeId}` devuelve JSON Schema y UI Schema.

Los perfiles se cargan individualmente desde `config/attribute-profiles/*.json`, configurable mediante `api-v5.attribute-profiles-location` (la carpeta es ahora la única fuente canónica; no se mantiene un archivo agregado duplicado). Si una instalación actualiza el JAR sin copiar esa carpeta, v5 utiliza perfiles internos mínimos de compatibilidad y el proceso continúa arrancando. Al escribir una red, si `attributes` no está vacío, `attributes.@class` debe identificar uno de los perfiles instalados. La validación exhaustiva contra JSON Schema queda como endurecimiento posterior.

### Operación y runtime

| Método | Ruta | Descripción |
|---|---|---|
| GET | `/api/v5/capabilities` | Motor activo, acciones, propiedades, formatos y comandos disponibles. |
| GET | `/api/v5/runtime/summary` | Procesos en curso y contadores globales. |
| POST | `/api/v5/networks/{id}/commands` | Ejecuta un comando sobre una red. |
| POST | `/api/v5/network-command-batches` | Ejecuta un comando sobre varias redes. |

El cuerpo de un comando es:

```json
{
  "type": "RUN_ACTION",
  "actionName": "HARVESTING_ACTION",
  "incremental": false
}
```

Los tipos disponibles son:

- `RUN_ACTION`: requiere `actionName` configurado.
- `RUN_ENABLED_ACTIONS`: en legacy, **Ejecutar flujo programado ahora** aplica la misma selección que una ejecución programada, incluso si la fuente no tiene cron. Una acción con `enabled=true` y `scheduleEnabled=false` se puede ejecutar por separado con `RUN_ACTION`. En Flowable, el comando inicia el proceso principal `networkProcessing`. [Configuración en Admin](WORKFLOW_ACTIONS.md#source-actions-and-scheduling)
- `CANCEL_ALL`: detiene y limpia la cola de la red.
- `RESCHEDULE`: vuelve a programar la red según su cron.

Los comandos devuelven `202 Accepted` y un recibo con `requestId`, red, hora, resultado, mensaje y ruta de runtime. Los lotes devuelven un recibo padre y un resultado hijo por red en el orden solicitado. Si una red tiene la acción deshabilitada, su hijo indica `REJECTED` y explica el motivo. Se conservan los resultados del resto de redes. En el motor legacy, el `requestId` de cada hijo admitido para `RUN_ACTION` identifica el grupo de workers en `GET /api/v5/runtime/executions`. [Verificación desde el admin](archive/verification/ADMIN_UI_OPERACIONES.md)

El runtime declara `engineType` y `cancellationScope`. En legacy el alcance de cancelación es la red; en Flowable puede ser un proceso.

### Recursos añadidos tras la iteración inicial (septiembre 2026)

Verificados en `ApiV5ManagementController`, `ApiV5ApplicationActionController`, `ApiV5WorkerConfigurationController`, `ApiV5DarkController` y `ApiV5NetworkTransferController`:

| Método | Ruta | Descripción |
|---|---|---|
| GET/POST/PUT/DELETE | `/api/v5/application-actions` (más `/{actionKey}`, `/{actionKey}/usage`, `/{actionKey}/move`, `/refresh`) | Catálogo global de acciones y su uso. |
| GET/POST/PUT | `/api/v5/indexing-profiles` y `/{workerKey}` | Perfiles de indexación del motor legacy. Los administradores pueden crear, duplicar y editar perfiles personalizados. [Configuración y ejemplo](WORKFLOW_ACTIONS.md#custom-indexing-profiles). |
| GET | `/api/v5/worker-configurations` | Configuraciones de workers por instalación. |
| GET/PUT | `/api/v5/worker-configurations/{workerKey}` | Consulta o actualiza los parámetros. En perfiles de indexación Solr conserva los valores omitidos. En los demás workers reemplaza la configuración. |
| DELETE | `/api/v5/worker-configurations/{workerKey}` | Solo ADMIN. Elimina la configuración de un worker no disponible (204). Devuelve 404 si no existe y 409 si está disponible o es un perfil de indexación. |
| POST | `/api/v5/dark/naans/{arkNaan}/preview`, `.../stage`, `.../reconcile` | Operaciones dARK por NAAN (las rutas reales son por NAAN, no `networks/{networkId}`). |
| GET/POST | `/api/v5/network-transfers` | Transferencias entre redes. |
| GET/POST/PUT/DELETE | `/api/v5/users` y `/api/v5/users/{username}` | Administración de usuarios locales (ADMIN). |
| GET/POST/PUT/DELETE | `/api/v5/service-accounts` y `/api/v5/service-accounts/{id}` | Administración de identidades técnicas (ADMIN). |
| GET/POST/DELETE | `/api/v5/service-accounts/{id}/tokens` y `.../tokens/{tokenId}` | Listado, emisión y revocación de tokens (ADMIN). |
| POST | `/api/v5/networks/{id}/metadata-cleanup/preview` | Vista previa de limpieza de metadata. |
| GET/POST | `/api/v5/validators` y `/api/v5/transformers` (con `/{id}`, `/{id}/rules`, `/{id}/rules/{ruleId}`, `/{id}/clone`, `/{id}/export`, `/{id}/usage`) | CRUD, clonado, uso y exportación de reglas y transformaciones. |

### Uso de una acción global

`GET /api/v5/application-actions/{actionKey}/usage` conserva su contrato para clientes existentes.
En el motor legacy, los conteos y el listado se calculan a partir de las propiedades históricas
de las fuentes. Pueden incluir fuentes inactivas u omitir fuentes programadas. Un resultado
de cero no garantiza que la acción esté en desuso.

Al deshabilitar una acción, Admin pide revisar los flujos de las fuentes sin consultar
este endpoint. Para revisar una fuente concreta, consultá
`GET /api/v5/networks/{networkId}/actions/{actionKey}` y comprobá el estado global,
la habilitación y la programación de la acción junto con el horario de la fuente.
La deshabilitación global conserva las configuraciones individuales.

### Configuración compartida para publicar y retirar

En legacy, consultar `GET /api/v5/application-actions/{actionKey}` y usar
`definition.workerKeys` para identificar la configuración activa. Por ejemplo,
`XOAI_DELETE_ACTION` usa `xoaiIndexer` cuando se consolida y `xoaiDeleteWorker`
si aún conserva un destino, campo de red o carril diferente.

Para modificar XOAI, semántica por API o semántica precalculada, leer primero
`GET /api/v5/worker-configurations/{workerKey}` y enviar en el `PUT` la
configuración completa del worker activo. Estas tres configuraciones se
reemplazan al guardar. Al consolidar, omitir `executeIndexing` y `executeDeletion`.
Las claves antiguas guardadas con `available=false` se pueden consultar, pero
rechazan escrituras con `WORKER_CONFIGURATION_UNAVAILABLE`.
[Claves y actualización](WORKFLOW_ACTIONS.md#upgrading-shared-solr-settings).

### Filtros de perfiles de indexación

Al crear un perfil, indicá una colección propia en `configuration.solrUrl`. El resto de los parámetros toma los valores predeterminados del descriptor. El filtro inicial de un perfil personalizado es vacío. Al editarlo por `PUT /api/v5/indexing-profiles/{workerKey}`, enviá también el `identifier` original y el `name`.

En ambas rutas de actualización, omitir un campo de `configuration` conserva su valor guardado. Por ejemplo, enviar `{"configuration":{"pageSize":75}}` a `PUT /api/v5/worker-configurations/thesisIndexer` mantiene el filtro, la URL y el carril de ejecución. En tesis y perfiles personalizados, `"filterExpression": ""` acepta todos los registros válidos activos. Una expresión inválida o `null` produce HTTP 422 y deja intacta la configuración. Frontend original sigue rechazando ese campo.

Si falta `filterExpression` en la configuración guardada de tesis, la indexación devuelve HTTP 409 con `THESIS_FILTER_REQUIRED`. El bloqueo alcanza a todo plan programado o de **Ejecutar todo** que incluya esa indexación, antes de encolar tareas. La retirada manual sigue disponible. Revisá y guardá el filtro en Admin antes de volver a ejecutar el plan. [Guía de operación](WORKFLOW_ACTIONS.md#thesis-portal)

## Seguridad

La configuración de v5 está en `lareferencia-lrharvester-app/config/application.properties.d/10-api-v5.properties`.

La autenticación de v5 usa usuarios locales de PostgreSQL y sesiones web JDBC;
las integraciones usan tokens Bearer de cuentas técnicas. No se acepta HTTP Basic
ni se delega la identidad en OIDC/Keycloak. El rol global `ADMIN` puede administrar
el sistema; usuarios `READER`, `DASHBOARD` y cuentas técnicas solo leen redes asignadas en sus respectivas superficies. La
autorización filtra las listas antes de paginar y verifica los IDs directos de
red/snapshot contra su red propietaria. Consultas diagnósticas `POST` son de
lectura desde la autorización, aunque siguen sujetas a protección CSRF por su
método HTTP. CORS queda cerrado por defecto; más detalles y bootstrap en
[`AUTHENTICATION.md`](AUTHENTICATION.md).

## Errores

Los fallos de negocio y validación usan `application/problem+json` y RFC 9457:

```json
{
  "type": "urn:lareferencia:api:v5:network_not_found",
  "title": "NETWORK_NOT_FOUND",
  "status": 404,
  "detail": "Network 123 was not found",
  "code": "NETWORK_NOT_FOUND",
  "traceId": "..."
}
```

Los errores de validación incluyen además `violations` con los campos afectados.

## Plantillas y formatos dARK

`GET /api/v5/dark/metadata-options` devuelve las plantillas importables en `templates` y los destinos bibliográficos instalados por origen en `crosswalks`. La configuración de `stage` admite `l1TransformersByNetwork`, `l1TransformersBySchema` y `l2FormatsBySchema`. Para quitar una asignación envía el mapa actualizado, incluso si queda vacío.

En la vista previa, `originalMetadata` conserva el significado del campo del minter y contiene el XML que se enviará. `metadataSchema` identifica la salida y `sourceSchema` el origen. Si se aplica una conversión, `sourceXml` contiene además el XML almacenado.

## Evaluación de colecciones dARK

Los administradores pueden evaluar los registros activos de la última cosecha finalizada de una red. La evaluación utiliza la misma preparación de metadatos que el envío. La autorización y la aceptación por el minter se comprueban al enviar.

| Método | Ruta | Resultado |
| --- | --- | --- |
| GET | `/api/v5/dark/networks/{networkId}/evaluation-source` | Devuelve la red, el esquema almacenado (`sourceSchema`), el ID de la cosecha y la cantidad de registros activos. |
| POST | `/api/v5/dark/networks/{networkId}/evaluations` | Acepta `{"snapshotId":17,"transformerId":null}` y devuelve HTTP 202 con el ID de la evaluación. El valor `null` selecciona la plantilla incluida para el esquema de origen, incluso si hay un perfil guardado. Un ID aplica ese transformador solo a esta ejecución. |
| GET | `/api/v5/dark/evaluations/{id}` | Devuelve el estado (`RUNNING`, `COMPLETED` o `FAILED`), el avance, la cantidad de registros aptos, la cobertura de campos y los fallos agrupados por motivo. |

Cada registro fallido se cuenta una vez, por el primer motivo que impidió prepararlo. El informe muestra hasta cinco identificadores OAI de ejemplo por motivo. La cobertura de título, autores, año, tipo, idioma, editorial, derechos e identificadores alternativos se calcula sobre los registros aptos. El mapa `targetSources` agrupa sus destinos por origen de la URL. Solo el título es obligatorio entre los campos bibliográficos. También se necesita una URL HTTP o HTTPS válida y el XML original. Si la ejecución se interrumpe, se conserva el avance de la última página procesada.

Cada instancia del cosechador admite una evaluación simultánea. Iniciar otra durante su ejecución o pedir una cosecha que ya fue reemplazada devuelve HTTP 409. Los diez informes más recientes se guardan en memoria hasta que se reinicia la instancia o se reemplazan por informes nuevos. La evaluación lee el catálogo y los metadatos en modo de consulta y es independiente del seguimiento y de la reserva de ARKs.

## OpenAPI y pruebas

- Especificación OpenAPI: `/api/v5/openapi`.
- Interfaz Swagger: `/api/v5/docs`.
- OpenAPI: `/api/v5/openapi`; Swagger UI: `/api/v5/docs`.
- Prueba inicial de contrato: `ApiV5ManagementControllerTest` verifica paginación basada en cero y Problem Details.
- Comando validado:

```bash
cd lareferencia-lrharvester-app
mvn -f pom.xml -Dtest=ApiV5ManagementControllerTest clean test
```

OpenAPI queda limitado al paquete y rutas v5. Para probar autenticación local,
sesiones, CSRF, grants y tokens, consultar la matriz de verificación de
[`AUTHENTICATION.md`](AUTHENTICATION.md).

## Límites actuales y siguientes pasos

- No hay tabla ni historial persistente de comandos: los recibos representan aceptación HTTP, no una ejecución durable.
- No se modificaron `INetworkActionExecutor`, TaskManager, Flowable ni los workers.
- No se añadió CRUD masivo de registros, bitstreams o metadata; la API ofrece diagnóstico y lectura XML puntual.
- Admin React se sirve desde `admin-static/` bajo `/admin/`; Dashboard React desde `dashboard-static/` bajo `/dashboard/`. No existe fallback AngularJS `/legacy`.
- Las superficies `/rest`, `/public` y `/private` no son interfaces soportadas ni deben utilizarse como alternativa a v5.
