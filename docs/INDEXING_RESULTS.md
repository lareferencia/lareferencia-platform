# Resultados de indexación por worker

Cada snapshot conserva el último resultado terminado de cada bean indexador en
una columna JSONB `networksnapshot.indexing_results`. La clave es el nombre del
bean Spring, no la clase del worker ni el esquema de destino. El nombre de la
acción queda como contexto del resultado.

El resultado tiene `status` (`INDEXED` o `FAILED`), `actionName`, `finishedAt` UTC
y un motivo breve `error` cuando falla. Un reintento reemplaza solamente la entrada
del mismo bean. No se guardan pendientes ni un historial de intentos en esta columna.

`indexstatus` se conserva como resumen legacy de los resultados registrados:
si alguno falló, `FAILED`; si todos fueron correctos, `INDEXED`; sin resultados,
`UNKNOWN`. No intervienen los indexadores habilitados que todavía no corrieron.
Los snapshots históricos conservan su valor legacy hasta registrar resultados
nuevos; no se infieren éxitos por worker desde el resumen antiguo.

`SnapshotIndexingService` es el único escritor de ambas columnas. Bloquea la fila
durante una transacción corta para incorporar un resultado y actualizar el resumen
sin perder escrituras concurrentes. La finalización se persiste en una transacción
independiente de las páginas del worker. Las columnas no son actualizables mediante
un guardado JPA general de `NetworkSnapshot`, para impedir que una entidad vieja
sobrescriba los resultados nuevos. `ISnapshotStore.markAsIndexed` permanece como
adaptador legacy; no puede esconder fallos ya registrados.

`BaseIndexerWorker` cubre el cierre normal, errores de preparación o procesamiento,
excepciones, cancelaciones y errores parciales manejados dentro del worker.
Solo confirma éxito después del commit y sin errores registrados. Una cancelación
anterior a entrar al worker no genera resultado. Las exclusiones por filtros,
registros no válidos y textos vacíos o por debajo de los umbrales semánticos siguen
sin considerarse errores; fallos al obtener metadatos, transformar, enviar a Solr
o generar embeddings sí se registran como fallo.

Al reiniciar la validación, `resetSnapshotValidationCounts` limpia el mapa y el
resumen, dentro de la misma transacción de validación. Un contador interno
`generation` en el JSON evita que una indexación anterior terminada tarde vuelva a
publicar su resultado después de esa limpieza. Este contador no se expone en la API v5.

La API v5 devuelve un mapa `indexingResults` en las respuestas de snapshots y
resúmenes de fuentes. La administración muestra un indicador compacto `OK`,
`Fallo` o `—` en el listado, el historial y el detalle de la fuente. Al pulsarlo,
un modal del snapshot muestra cada indexador, resultado, fecha y motivo del fallo.
La acción y el nombre técnico del bean se despliegan por indexador. Los mensajes
están disponibles en español, inglés y portugués.

## Cuándo se reconstruye el índice

Cada incremental de SQLite describe los cambios desde `previousSnapshotId`. El
worker solo aplica esos cambios si tiene identidad de documento, el manifiesto
indica `INCREMENTAL`, el padre tiene un resultado `INDEXED` para ese mismo bean y
el intento anterior de ese bean en el snapshot actual no terminó en `FAILED`.
La decisión se toma incluso si hay cero cambios. Basta con los resultados de
PostgreSQL del padre, aunque sus archivos históricos ya se hayan retirado.

Por ejemplo, si Frontend publicó el snapshot 101 y OAI-PMH falló, al indexar
el 102 Frontend puede aplicar el incremental y OAI-PMH reconstruye la red completa.
También se reconstruye si falta el padre, su resultado, la identidad o el manifiesto.
El log del snapshot indica el worker, el snapshot y el motivo de la reconstrucción.

La reconstrucción usa el último snapshot válido. No requiere volver a cosechar
ni validar si su SQLite y sus metadatos están íntegros. Comprueba SQLite antes
de borrar los documentos de la red. Una baja o un registro inválido no necesita
XML. Si falta el XML de un registro válido, la ejecución falla y el índice puede
quedar parcial. Tras reparar los archivos, volver a ejecutar la indexación.
Un intento incremental posterior al fallo registrado reconstruye la red.

## Idiomas en la cosecha OAI-DC

En nuevas conversiones de `oai_dc` a `xoai`, Harvester mantiene `none` como
marcador de ausencia de calificador. Si el valor declara un idioma, lo añade
como cuarto nivel. La conversión respeta el orden de las ocurrencias de cada
término, el idioma heredado de `oai_dc:dc` y la cancelación con `xml:lang=""`.
Se aplica a los 15 términos de Dublin Core simple.

| Entrada | Ruta XOAI almacenada | Salida OAI-DC |
|---|---|---|
| `<dc:title xml:lang="es">Atlas</dc:title>` | `dc.title.none.es` | `<dc:title xml:lang="es">Atlas</dc:title>` |
| `<dc:title>Atlas</dc:title>` sin idioma heredado | `dc.title.none` | `<dc:title>Atlas</dc:title>` |
| XOAI nativo de DSpace | `dc.title.es` | Título sin etiqueta de idioma |
| XOAI nativo de DSpace | `dc.description.abstract.pt_BR` | Descripción con `xml:lang="pt-BR"` |

XOAI nativo conserva su estructura. La conversión desde DIM sigue la
convención de DSpace y la de IMF conserva sus valores planos. La salida DIM
representa `dc.title.none.es` y `dc.title.es` con `lang="es"` y sin calificador.
Conserva el calificador `abstract` de `dc.description.abstract.es`.

**Reglas existentes.** En registros convertidos desde OAI-DC, `dc.title.none`
sigue alcanzando todos los títulos. Revisar `dc.title.none:value` y los XPath
que solo leen hijos directos. Estos solo encuentran títulos sin idioma en la
nueva estructura. El selector `dc.title` también incluye títulos alternativos.
Las reglas de movimiento y eliminación de duplicados mantienen su comportamiento
y pueden descartar idiomas antes de publicar. Ver [selección de valores XOAI](VALIDACION_COMPATIBILIDAD.md#selección-de-valores-xoai).

## Valores directos de Dublin Core en XOAI

Una regla puede escribir un `field` llamado `value` directamente en
`dc.title`. Los conversores activos lo publican como un título sin calificador
ni idioma, igual que `dc.title.none`. Esta equivalencia se aplica al leer
los términos que admite cada formato. El XML almacenado, la salida `xoai`
y los selectores de las reglas conservan la diferencia entre las dos rutas.

Por ejemplo, si el XML contiene estos títulos en este orden, OAI-DC devuelve
las tres primeras filas. La última repite el primer valor sin idioma.

| Ruta | Texto | Salida OAI-DC |
|---|---|---|
| `dc.title` | Atlas | `<dc:title>Atlas</dc:title>` |
| `dc.title.none.es` | Atlas | `<dc:title xml:lang="es">Atlas</dc:title>` |
| `dc.title.none` | Maps | `<dc:title>Maps</dc:title>` |
| `dc.title.none` | Atlas | Se omite por duplicado |

Cada formato mantiene sus filtros y límites. METS puede elegir un título
principal distinto si el primero era directo. DIM genera un `dim:field`
sin `lang` ni `qualifier` para el valor directo. Harvester conserva el orden
de los valores de un mismo término en Entities DC y genera campos estructurados
en OpenAIRE sin usar el nombre del término como idioma. Se mantiene la prioridad
de los códigos COAR para el tipo documental y el acceso.

**Actualización.** No se requiere migración ni recosecha. Si se usan plantillas
externas, actualizar las de OAI-PMH y las de Harvester. Verificar por separado
las personalizaciones. Los conversores históricos VuFind, VuFind 4 y RCAAP
conservan su comportamiento.

| Destino | Cómo actualizar registros existentes |
|---|---|
| Respuestas OAI-PMH | El proveedor usa el XML de `item.compile` al responder. Si ya contiene los valores, basta con cargar las plantillas nuevas. El cambio de plantilla no modifica la fecha del registro. Los consumidores incrementales pueden necesitar volver a pedir registros antiguos. |
| Campos Solr del proveedor | Ejecutar una indexación OAI-PMH completa de las fuentes afectadas. Comprobar `metadata.dc.type` y la selección en los contextos `/thesis` y `/lareferencia`. Pueden incorporarse registros antes ausentes. |
| VuFind 5 | Reindexar las fuentes con identificadores locales directos o referencias directas de IBICT. Ver [campos y perfiles](VUFIND5LR.md#elección-del-perfil). |

## Deduplicación en la salida OAI-DC

En `GetRecord` y `ListRecords` el proveedor lee el XOAI de `item.compile`.
Solo interpreta el cuarto nivel como idioma. El tercer nivel puede ser un
calificador como `doi` o `iso`. La salida omite la etiqueta para `none`, `*`,
valores vacíos y etiquetas que no tengan la forma admitida. El elemento
`dc:language` sigue describiendo el idioma del recurso.

Cada registro conserva la primera aparición de cada combinación de término
de salida, idioma publicado y texto exacto. `pt_BR` y `pt-br` son equivalentes
para esta comparación. El texto distingue mayúsculas, acentos y espacios.
Si tres títulos «Atlas» aparecen en `dc.title.none.es`, `dc.title.none.pt`
y `dc.title.none`, se publican los tres. En cambio, `dc.title.es` y
`dc.title.pt` con el mismo texto se publican una sola vez sin idioma.
Consultar el formato `xoai` para recuperar las rutas almacenadas.

**Actualización.** Si la configuración se monta por separado, actualizar primero
las plantillas de `config/crosswalks/oai/metadataFormats/` del proveedor y
después `config/mdfcrosswalks/` y `config/beans/mdformats.xml` de Harvester.
Incluir `imf2xoai.xsl` junto a `oai_dc2xoai.xsl`. Comparar `GetRecord` en los
formatos `xoai`, `oai_dc` y `dim` con un título traducido y otro sin idioma.

La nueva conversión se aplica a los registros que vuelvan a recibirse.
Puede convivir con registros históricos sin migrarlos ni forzar una recosecha
por este cambio. Revalidar o reindexar no recupera idiomas descartados en el
pasado. El cambio de salida se aplica sin reindexar ni modificar los datestamps.
Un cliente incremental puede necesitar volver a pedir registros anteriores.
Ver el [contrato de compatibilidad](../lareferencia-oai-pmh/docs/testing/oai-compatibility-contract.md#oai-dc-deduplication).

## Procedencia en las descripciones

Las notas administrativas de `dc.description.provenance` se excluyen tanto en
la forma plana de RC6 como en la anidada, por ejemplo
`dc.description.provenance.none`. Se conservan las descripciones normales,
los resúmenes y la procedencia técnica de la cosecha en `about/provenance`.

| Destino | Cómo actualizarlo |
|---|---|
| Respuestas `oai_dc`, `rdf`, `etdms` y `didl` | Actualizar las cuatro plantillas homónimas en `config/crosswalks/oai/metadataFormats/` del proveedor. Se aplican al leer el XML ya almacenado. |
| Campo Solr `metadata.dc.description` | Actualizar `config/mdfcrosswalks/xoai2provider.xsl` de Harvester. Para corregir documentos existentes sin cambios, ejecutar una indexación OAI-PMH completa de las fuentes afectadas. |

Antes de reconstruir, revisar el destino Solr y el efecto sobre las
[bajas temporales](#bajas-temporales-de-oai-pmh). No se requiere recosechar
ni cambiar el esquema de Solr.

**Alcance de la exclusión.** Las notas siguen disponibles en `item.compile`
y en las respuestas completas `xoai` y `dim` si forman parte del XML publicado.
Para comprobarlo, elegir un registro que tenga una nota y un resumen, consultar
`GetRecord` en los distintos formatos y verificar que solo el resumen figure
como descripción bibliográfica. Si las notas deben ser privadas, revisar las
reglas de transformación de la fuente antes de publicar.

## Bajas temporales de OAI-PMH

El proveedor anuncia `deletedRecord=transient` en `Identify`. En una indexación
incremental de XOAI con `indexDeletedRecords=true` (valor predeterminado), un
registro público que se elimina, deja de validar o queda fuera del filtro se
sustituye por una cabecera con `status="deleted"`. Conserva su identificador y
sus conjuntos anteriores, lleva la fecha UTC de la baja y no contiene metadatos.
La cabecera se puede consultar con `GetRecord`, `ListIdentifiers` y `ListRecords`.

Solo se consultan en Solr las posibles bajas, en lotes de hasta 100 identificadores.
No se crean cabeceras para registros privados, de otra red o nunca publicados.
Repetir una baja no renueva su fecha. Si la consulta falla o devuelve resultados
parciales, la indexación falla. Con `indexDeletedRecords=false` se mantiene el
borrado físico. Frontend y el índice semántico conservan su comportamiento.

**Límites para los cosechadores externos.** Las cabeceras desaparecen al
reconstruir o desindexar la red, o al volver a publicar el registro. Las bajas
anteriores a la actualización no se recuperan. Los registros activos siguen
usando la fecha de origen. Por ejemplo, si un registro vuelve a ser válido el
12 de diciembre con fecha de origen del 1 de octubre, una cosecha desde el
11 de diciembre puede no detectar el alta. También puede pasar con cambios
locales que no alteran la fecha de origen. Para reconciliar el inventario hay
que comparar los identificadores activos de una cosecha completa con los
almacenados por el cliente.

La actualización usa los campos existentes del core OAI. No requiere cambiar
el esquema, la configuración, ni reconstruir la red para activar las bajas.

## Desindexar una red

Las acciones de Frontend, OAI-PMH e indexación semántica invalidan los éxitos
de los indexadores afectados **antes** de enviar el borrado a Solr. Se retiran
las entradas `INDEXED` del último snapshot válido y de su padre inmediato. Así se
cubre tanto un reintento del mismo snapshot como la próxima cosecha. Se conservan
los fallos y los resultados de los demás destinos. El resumen se recalcula y
puede seguir mostrando `INDEXED` si otro worker mantiene su éxito.

Si falla la invalidación se detiene el borrado. Si falla el borrado o su
confirmación, la próxima indexación reconstruye la red por precaución.
El borrado hace commit y comprueba que no queden documentos de la red.

| Acción | Destino de borrado por defecto |
|---|---|
| Frontend | `frontend.solr.url` |
| OAI-PMH | `xoai.solr.url` |
| Semántica por API | `semantic.solr.url` o, si falta, `frontend.solr.url` |
| Semántica precalculada | `indexing.embeddings.solr-url` o, si falta, `frontend.solr.url` |

En el motor legacy, las propiedades de instalación dan los valores iniciales.
Frontend, XOAI y los dos indexadores semánticos usan la configuración del
publicador para retirar. Si una configuración anterior difiere en `solrUrl`,
`solrNetworkIDField` o `serialLaneId`, la retirada sigue usando ese worker.
Para unificar, alinear los tres valores y actualizar el catálogo en Admin.
Consultar la [tabla de destinos y workers](WORKFLOW_ACTIONS.md#choosing-solr-destinations).

Si Frontend y los indexadores semánticos comparten colección, retirar una red
del índice semántico elimina también sus documentos del buscador común. Una
reconstrucción completa reemplaza los documentos de la red, incluso si la
publicación nueva aplica un filtro. Conviene reservar una colección propia
para OAI-PMH, otra para tesis y una por cada portal independiente. Comprobar
el destino físico en Solr cuando se usen alias o proxies. La validación de
las URL no detecta todas las coincidencias.

En XOAI, `XOAI_DELETE_ACTION` selecciona `UNINDEX` sobre `xoaiIndexer` al
consolidar. Los indicadores antiguos `executeDeletion` y `executeIndexing`
no impiden la consolidación. Revisarlos antes de actualizar si se habían
personalizado. El bean `xoaiDeleteWorker` sigue disponible para XML anteriores
y Flowable. El borrado se confirma y se verifica aunque no haya paginador.

Los XML anteriores siguen admitidos. El mapa opcional `indexerUrls` relaciona el
nombre del bean que publica con su URL de Solr. Si falta, el borrado se verifica
igualmente y queda un aviso en el log. En ese caso hay que ejecutar una indexación
completa tras desindexar, antes de retomar los incrementales. Para que la
invalidación sea automática, incluir el mapa en el worker de borrado. Ejemplo
para el XOAI estándar de LA Referencia

```xml
<property name="indexerUrls">
    <map>
        <entry key="xoaiIndexerWorker" value="${xoai.solr.url}"/>
    </map>
</property>
```

El XML de XOAI para RCAAP usa `rcaapXoaiIndexerWorker` como clave.

**Cuándo forzar una completa.** Los resultados guardados no detectan una
restauración externa de Solr, una interrupción sin resultado persistido, una
escritura externa ni cambios de core, filtros o XSLT. En esos casos, o si hay
dudas sobre un índice anterior a esta corrección, ejecutar una indexación
completa por destino afectado. Evitar ejecutar publicaciones y borrados
simultáneos para la misma red y core.

## Migración existente

La comprobación de continuidad y la desindexación reutilizan los resultados
existentes. No requieren ninguna migración adicional.

La migración está incorporada en `lareferencia-shell` como
`src/main/resources/db/migration/V5.0.0.17__Snapshot_indexing_results.sql`.
Antes de arrancar esta versión sobre una base existente, reconstruir el shell
con los nuevos recursos y ejecutar su comando habitual `database_migrate`
(también utilizado por `init-db`). Flyway registra la versión aplicada.

La migración añade una sola columna, mantiene los estados legacy históricos y
es compatible con bases que ya ejecutaron el SQL separado
`lareferencia-lrharvester-app/config/sql/snapshot-indexing-results.sql`.
Ese script permanece disponible como alternativa manual. No se requieren tablas
nuevas ni índices adicionales.

## Verificación

Pruebas de cierre del worker y errores manejados:

```sh
mvn -pl lareferencia-core-lib -am \
  -Dtest=BaseIndexerWorkerTest,IndexingWorkerErrorTest,FullRebuildReadFailureTest,FullUnindexerWorkerTest,IndexerWorkerEmptyDeltaTest,IncrementalContentFilterTest \
  -Dsurefire.failIfNoSpecifiedTests=false test
```

Las pruebas PostgreSQL son optativas y usan `create-drop`. Requieren una base
descartable exclusiva, con usuario `postgres` y contraseña de prueba
`indexing-test`; nunca se debe pasar la base del harvester:

```sh
mvn -pl lareferencia-core-lib -am \
  -Dtest=SnapshotIndexingServiceIntegrationTest \
  -Dsurefire.failIfNoSpecifiedTests=false \
  -Dindexing.test.jdbc-url=jdbc:postgresql://127.0.0.1:PUERTO/indexing_test test
```

Para comprobar la recuperación con Solr y PostgreSQL descartables, iniciar
Docker y ejecutar desde la raíz de la plataforma

```sh
mvn -Plareferencia -pl lareferencia-lrharvester-app -am \
  -Dtest=SolrUnindexConfigurationTest,SemanticIndexerPipelineIntegrationTest \
  -Dsurefire.failIfNoSpecifiedTests=false test
```

La prueba publica un documento en Frontend, copia la validación a un snapshot
hijo sin cambios y desindexa la red desde el worker semántico que comparte el
core. Comprueba en Solr que el documento desaparezca y que el siguiente
incremental lo recupere mediante una reconstrucción automática. El caso XOAI
comprueba que el modo de solo borrado confirme la operación, conserve los
documentos de otra red y permita volver a publicar la red desindexada.

Pruebas de contrato de API y UI:

```sh
mvn -pl lareferencia-lrharvester-app -am \
  -Dtest=ApiV5IndexingResultsTest -Dsurefire.failIfNoSpecifiedTests=false test
cd lareferencia-lrharvester-admin-web
npm test -- src/features/networks/IndexingResults.test.tsx
npm run typecheck
```
