# Validación y transformación de perfiles existentes

El motor abre las filas de reglas con los nombres actuales y los de los paquetes históricos `org.lareferencia.backend.validation.validator` y `org.lareferencia.backend.validation.transformer`. Resuelve el tipo al cargar la regla, también para el validador embebido de normalización. Los textos de diccionarios, expresiones y descripciones conservan su valor. La actualización de binarios no requiere una migración de perfiles.

## Progreso de la validación por bloques

El porcentaje de avance de la tarea sigue contando cada registro. El cosechador guarda los contadores de registros válidos y transformados cada 1.000 registros procesados y al finalizar. Si la tarea procesa menos de 1.000 registros, los contadores se actualizan al cierre. Una cancelación normal guarda el bloque parcial y deja la validación detenida.

En una validación incremental, los contadores parciales corresponden a los registros nuevos y modificados. Los totales finales incluyen los registros heredados y excluyen las bajas. El cosechador reemplaza los diagnósticos de los registros modificados y conserva los de los registros sin cambios. En una validación completa genera los diagnósticos desde cero.

La validación incremental lee las bajas y después los cambios activos sin cargar toda la lista en memoria. Si el catálogo histórico carece de la columna `change_type`, el cosechador realiza una validación completa. También se puede elegir la validación completa para volver a procesar todos los registros activos. Estos cambios no requieren migrar bases ni editar perfiles.

Cuando el perfil incluye **dARK Enrichment**, la regla consulta el seguimiento local por página y solo agrega ARK publicados. Si una regla previa cambia el identificador OAI-PMH por otro que no figura en la página, lo consulta individualmente. La vista previa de un registro mantiene la consulta individual.

## Selección de valores XOAI

Desde RC7, una ruta simple selecciona los campos `value` del elemento indicado y de todos sus descendientes en orden documental. Se conservan las repeticiones. La misma selección se aplica al validar, evaluar filtros de indexación, transformar, sustituir y eliminar valores.

Por ejemplo, un registro tiene un título directo en `dc.title`, otro en `dc.title.es` y una variante en `dc.title.alternative.en`.

| Selector | Valores que alcanza en ese registro |
|---|---|
| `dc.title` | Los tres títulos, incluida la variante |
| `dc.title:value` | Solo el título directo, como hacía antes `dc.title` |
| `dc.title.*` | El título en español y la variante, sin el título directo |
| `dc.title.alternative` | La variante en inglés |
| `dc.title:language` | Solo los campos llamados `language` directamente en `dc.title`, si existen |

El comodín `*` conserva su alcance anterior en cualquier posición. El marcador `.$` sigue seleccionando el contenedor. Los XPath escritos o guardados se evalúan tal como están. Los [perfiles de exportación de Shell](METADATA_EXCHANGE_FORMAT.md#52-selectores-y-comodines) tienen su propia sintaxis de selección.

**Antes de actualizar**, revisá las reglas que quitan o mueven valores, conservan el primero o cuentan ocurrencias. Para mantener la selección directa de una ruta simple, añadí `:value` al origen. Probá las reglas con un registro que combine valores directos, idiomas y calificadores. Un selector amplio como `dc.subject` también alcanza los valores de enriquecimientos que ya estén presentes al ejecutar la regla.

Los destinos de escritura siguen siendo exactos. Por ejemplo, al mover `dc.contributor.author` a `dc.creator.none`, la regla también mueve el texto de `dc.contributor.author.es` y elimina el valor original. El destino no hereda el idioma ni comprueba por sí mismo si ya existe un creador idéntico. Cada regla conserva sus límites y su propia política de duplicados.

Al [publicar valores directos](INDEXING_RESULTS.md#valores-directos-de-dublin-core-en-xoai), un título escrito en `dc.title` se trata como uno sin idioma en `dc.title.none`. Al validar, `dc.title.*` sigue excluyendo el valor directo. Usá `dc.title` si querés incluir ambos y sus variantes calificadas.

**Después de actualizar**, la primera validación por red recalcula el catálogo activo porque cambió la huella del motor. Prevé el tiempo de una validación completa. Si la selección afecta al XML publicado o a los filtros, ejecutá una [publicación completa de los índices afectados](WORKFLOW_ACTIONS.md#thesis-portal) para incluir los registros sin cambios. El cambio de selección por sí solo no requiere recosechar ni migrar la base de datos.

## Destino exacto en traducciones por diccionario

En **Traducción de contenido** (`FieldContentTranslateRule`), el destino
indica dónde escribir y también determina dónde se buscan duplicados.
Por compatibilidad, la comprobación puede incluir campos vecinos. Si se
activa el reemplazo y el texto traducido ya existe en ese conjunto, la
regla puede quitar el original sin agregar un valor en la ruta elegida.

Por ejemplo, con `dc.title.none.es = Mapa`, `dc.title.none.pt = Atlas` y
la traducción `Mapa → Atlas` aplicada al título en español, el resultado
depende del destino.

| Destino | Resultado con reemplazo |
|---|---|
| `dc.title.none.es` | Se conserva solo el título portugués porque la comprobación incluye los valores de `dc.title.none` y sus descendientes. |
| `dc.title.none.es:value` | Se conserva el título portugués y se escribe `Atlas` en español. |

Usá `:value` en el destino para comprobar únicamente los valores directos
de esa ruta. El sufijo no copia el idioma del origen. En diccionarios con
equivalencias encadenadas, por ejemplo `A → B` y `B → C`, el resultado puede
seguir dependiendo del orden de las ocurrencias.

Las plantillas incluidas de dARK L1 para XOAI y XOAI-OpenAIRE usan
`dark.language:value` en la regla 133. Si usás una copia guardada, podés
actualizar solo ese destino y verificar en la vista previa de L1 que
`spa` seguido de `es` produzca `es`. Se mantienen la selección del primer
idioma y la alternativa para códigos sin equivalencia. La corrección no
modifica automáticamente los perfiles guardados ni requiere recosechar.

## Extracción del año en dARK L1 XOAI

La plantilla incluida usa **Seleccionar valores por prioridad** con
`selection = all` en las reglas 51 y 52. Cada regla conserva una vez cada
año extraído, aunque el número también figure como texto independiente en
el origen. Las rutas simples ya incluyen los valores bajo un idioma, por lo
que se retiraron las búsquedas repetidas 53 y 54.

La regla 55 mantiene el orden de prioridad de publicación, creación, fecha
genérica, edición y cita. Si el primer grupo válido contiene dos años
distintos, se omite `year`. Para comprobar una copia guardada, probá un
registro sin fechas de mayor prioridad, con `Año 2022` y `2022` en
`dc.relation.citationedition` y `Revista (2020)` en `dc.identifier.citation`.
La vista previa de L1 debe mostrar `2022`. Compará las reglas 51 a 55 con
la plantilla incluida antes de adaptar la copia. Este cambio se limita a
XOAI y conserva las reglas del motor y el XML de L2.

## Efectos al actualizar

| Configuración existente | Efecto en la siguiente validación |
|---|---|
| Traducción de contenido | Un valor presente en otro campo ya no impide escribir el destino. Los calificadores de un mismo campo siguen compartiendo el control de duplicados. |
| Traducción prioritaria y alta condicional | El XML publicado incluye las modificaciones anteriores a la última coincidencia y las eliminaciones de duplicados cuando la condición es falsa. |
| Regex sobre identificadores | Las sustituciones sin efecto conservan la fecha y dejan de incrementar por sí solas el contador de transformados. |
| Expresiones de campo | Se aplica el cuantificador guardado en el modelo. Revisar especialmente perfiles con `ONE_ONLY`, `ZERO_ONLY`, `ZERO_OR_MORE` o `ALL`. |
| Limpieza de vacíos | También se eliminan los elementos de campo vacíos del XML, por ejemplo `<field name="title"/>`. |
| Todas las redes | El cambio de versión del motor invalida la huella anterior. La siguiente validación procesa todo el catálogo activo y genera una nueva base reutilizable. Los snapshots históricos conservan sus informes. |
| Reglas de año | La ejecución usa el año local de inicio. El primer proceso tras el cambio de año recalcula las redes con esa regla, incluso si está embebida en la normalización. |
| Verificación de URLs | Los registros heredados conservan el resultado hasta una validación completa. Se sigue usando HEAD y HTTP 200. Los límites por conexión y lectura son 5000 y 10000 ms. Pueden configurarse con las propiedades JVM positivas `lareferencia.validation.url.connectTimeoutMillis` y `lareferencia.validation.url.readTimeoutMillis`. |

## Casos de compatibilidad en limpieza y vocabularios

Estas optimizaciones se aplican al cargar el JSON que ya tiene el perfil. El administrador puede conservar la configuración. Los casos siguientes fijan qué valores sobreviven y qué se muestra en el diagnóstico.

| Regla o caso | Comportamiento que conserva el perfil |
|---|---|
| Duplicados exactos | Con `A, a, A` quedan `A, a` en ese orden. Se conserva el primer nodo con cada valor, incluidos sus atributos. |
| Conservar solo la primera ocurrencia | Con `A, B, A` queda el primer `A`. Un campo ausente o con un solo valor conserva su estado y la regla devuelve que el registro sigue igual. |
| Lista de exclusión | Se eliminan todas las ocurrencias con un valor que figure en la lista, por coincidencia exacta. Las demás mantienen su orden y sus repeticiones. |
| Vocabulario con prioridad | Gana el término que aparece antes en la lista configurada. A igual prioridad gana el primer nodo en el XML. Los valores ajenos al vocabulario se conservan, incluso si están repetidos. |
| Vocabulario único aceptado | Dos ocurrencias reconocidas hacen fallar la regla, aunque sean idénticas. Una ocurrencia aceptada de más de 255 puntos de código Unicode cuenta para la validez y su texto se omite del diagnóstico. El diagnóstico conserva el orden, las repeticiones y los avisos históricos. |
| Contenedores XML al eliminar campos | Un elemento hermano mantiene vivo el contenedor. Si solo quedan texto o comentarios, se elimina el contenedor vacío y se aplica el mismo criterio a sus ancestros. Se conserva la raíz del documento. |

## Presencia y cardinalidad por familia de reglas

En reglas de contenido y en cada comparación de una expresión, `n` es el número de valores del campo y `m` es el número que satisface la condición. En una regla XPath, `k` es el número de ocurrencias devueltas por el selector.

| Cuantificador | Contenido de campo | Comparación dentro de una expresión | Ocurrencias XPath |
|---|---|---|---|
| `ALL` | `m = n`, pasa con campo ausente | `m = n`, pasa con campo ausente | `k ≥ 1`, falla con selección vacía |
| `ONE_OR_MORE` | `m ≥ 1` | `m ≥ 1` | `k ≥ 1` |
| `ONE_ONLY` | `m = 1` | `m = 1` | `k = 1` |
| `ZERO_ONLY` | `m = 0` | `m = 0` | `k = 0` |
| `ZERO_OR_MORE` | `n = 0` o `m ≥ 1` | Siempre pasa | Siempre pasa |

Para exigir al menos un título y que todos los títulos cumplan una longitud, combinar una regla obligatoria de presencia con `ONE_OR_MORE` y otra obligatoria de longitud con `ALL`. En expresiones compuestas, los operadores booleanos se aplican después de evaluar cada comparación. La regla de vocabulario único aceptado tiene su propio criterio fijo y exige exactamente una ocurrencia del vocabulario completo cuyo término esté aceptado.

## Cambios voluntarios

### Añadir la regla de presencia de título desde el admin

El perfil distribuido de Nodo Central ya incluye **Title — Presence**. En un perfil instalado, cada administrador decide si quiere rechazar registros que lleguen a la validación sin título. La edición se aplica a todas las fuentes que usen ese validador en su próxima validación.

1. En **Validadores**, abrir el perfil existente y revisar sus **Reglas**. Si ya hay una regla obligatoria que exige al menos un título en el mismo campo, el perfil ya cubre la presencia. Conservar la regla **Title** con **Todos** (`ALL`) para que siga comprobando la longitud de cada título presente.
2. Pulsar **Añadir regla** y completar los campos con los valores del perfil de Nodo Central.

   | Campo del admin | Valor |
   |---|---|
   | Tipo | Validación por longitud de contenido |
   | Nombre | Title — Presence |
   | Descripción | Exige al menos un título con contenido |
   | Obligatoria | Sí |
   | Cuantificador | Uno o más (`ONE_OR_MORE`) |
   | Campo | `dc.title.*` |
   | Longitud mínima | `1` |
   | Longitud máxima | `2147483647` |

3. Pulsar **Guardar esta regla** y comprobar que aparecen **Title** y **Title — Presence** en el perfil. Si se omitió el título o todas sus ocurrencias tienen longitud cero, el registro fallará la nueva regla. Un título de al menos un carácter la satisface.

### Opciones de transformación y reversión

- **ReduceHeavyRecords** conserva su eliminación incondicional de los campos configurados. Para usar un límite, elegir **ReduceRecordsBySizeRule** e indicar `maxRecordSizeBytes` positivo y `fieldsToRemove`. Mide la serialización UTF-8 del DOM en ese punto de la cadena. Elimina los campos cuando el tamaño supera el límite.
- **FieldNameTranslateRule** y **FieldNameConditionalTranslateRule** mantienen el límite histórico de 101 ocurrencias. La opción `processAllOccurrences: true` recorre toda la selección original.
- Antes de volver a RC4, restaurar los perfiles que usen `ReduceRecordsBySizeRule` o `ImportEnrichments` y retirar `processAllOccurrences` de las reglas donde se haya guardado. **Title — Presence** usa una clase y un cuantificador disponibles en RC4. Para restaurar el comportamiento previo de ese perfil basta retirar la regla añadida. Validar de nuevo al cambiar de motor.

## Comprobar el impacto por red

Ejecutar el motor anterior y el actualizado sobre dos copias de la misma cosecha con los mismos perfiles, atributos de red, reloj y respuestas HTTP. Usar una validación completa. Guardar los perfiles con sus IDs de regla y el original de cada registro. Repetir sobre una tercera copia para medir por separado la adopción de las opciones voluntarias.

La utilidad trabaja sobre copias cerradas de los snapshots con los WAL consolidados. Compara registros activos por clave de catálogo y comprueba identificador, hash original y fecha cosechada antes de comparar resultados. Devuelve una línea JSON por registro con diferencias y una última línea de totales. Un código de salida distinto de cero invalida la comparación.

```sh
python3 testing/validation/compare_snapshots.py /copias/anterior/snapshot_42 /copias/actual/snapshot_42 > red-42.jsonl
```

Las claves `rule_<id>` identifican las reglas del perfil. El resumen cuenta aceptaciones, rechazos y cambios en el hash publicado, en el identificador y en los transformados. Un cambio exclusivamente de XML puede proceder de un transformador aunque coincidan todas las decisiones de validación. Para atribuirlo, reproducir el original con los dos motores y contrastar el contenido después de cada regla en orden.

## Verificar la compatibilidad

Compará la configuración serializada, el XML publicado y el indicador de transformación con el mismo perfil y XML de entrada en ambas versiones. Repetí la ejecución para detectar cambios en una segunda pasada.

Las regresiones de compatibilidad se ejecutan desde la raíz de plataforma.

```sh
mvn -pl :lareferencia-core-lib,:lareferencia-shell,:lareferencia-lrharvester-app -am \
  '-Dtest=PersistedRuleCompatibilityTest,PipelineRegressionTest,IncrementalValidationLifecycleTest,HarvesterProfileImportTest,ApiV5ProfileCompatibilityTest,URLExistFieldValidatorRuleTest' \
  -Dsurefire.failIfNoSpecifiedTests=false test
python3 -m unittest discover -s testing/validation
```

La prueba JPA guarda las definiciones de las 29 clases del catálogo anterior, cierra la transacción, ejecuta ambas cadenas sobre XML y vuelve a leer las filas para comparar el JSON literal. La prueba del worker comprueba el hash recuperando el XML del almacén de archivos y repitiendo la validación contra el resultado persistido en SQLite.

## Enriquecimientos SQLite

Instalar el archivo SQLite de una edición publicada de variante original en
`{store.basepath}/{RED}/enrichments/enrichments.sqlite`. Copiar primero con un nombre
temporal en el mismo directorio y renombrar al destino una vez completa la copia.
En el perfil del transformador, agregar `ImportEnrichments` e indicar
`enrichments.sqlite`. Cada fila de `fields` indica el productor, el campo de origen, un destino XOAI opcional y una condición numérica opcional. Se busca únicamente por `catalog_id`. El destino vacío reutiliza el origen y requiere la forma `esquema.elemento.calificador`.

| Productor | Campo publicado | Destino | Propiedades de ejemplo |
|---|---|---|---|
| rights | dc.rights.license_l2 | dc.rights.enr_license_l2 | value, jurisdiction, family, version |
| ford | dc.subject.ford_field | dc.subject.prd_ford_field | value, probability, advantage |
| ods | dc.subject.ods | dc.subject.prd_ods | value, probability |

Cada ocurrencia aceptada crea un elemento independiente con un `field` por propiedad de primer nivel de tipo texto, número o booleano. Se exige un `value` escalar no vacío. Los nulos, arreglos y objetos anidados se omiten. Todas las propiedades escalares del productor serán públicas en XOAI, incluidas las que añada en el futuro. Las propiedades detectadas en la red de referencia son informativas.

La regla evita duplicar grupos completos en el mismo destino. Dos códigos con la misma probabilidad o dos ocurrencias del mismo código con métricas diferentes se conservan. Para leer o borrar una ocurrencia completa, seleccionar su elemento por XPath. Una regla que borre solo `value` puede dejar métricas huérfanas. Conviene importar al final de las transformaciones y verificar que los perfiles de salida manejen los calificadores reservados.

Un archivo ausente se registra y la corrida continúa. Un archivo inválido
falla al inicializar. Instalar, cambiar o retirar la edición invalida la
reutilización incremental en la siguiente corrida.

En el Admin se puede elegir una **red de referencia** y un
archivo SQLite instalado en su carpeta de enriquecimientos. El formulario sugiere productores, campos y propiedades para las condiciones. También admite escribirlos manualmente. La regla guarda el nombre del archivo y cada red usa su propia copia.
Para probar los mapeos, abrir **Probar esta regla**, elegir el repositorio y la
cosecha, y cargar un registro por su identificador OAI-PMH.

Cada campo admite una condición numérica opcional sobre una propiedad de la misma ocurrencia.
El operador `gte` incluye la igualdad y `eq` exige igualdad numérica. Si falta la propiedad
o contiene texto, la condición falla. La vista previa muestra el valor observado y el resultado.

```json
{
  "filename": "enrichments.sqlite",
  "fields": [
    {"producer": "ford", "source": "dc.subject.ford_field", "destination": "dc.subject.prd_ford_field"},
    {"producer": "rights", "source": "dc.rights.license_l2", "destination": "dc.rights.enr_license_l2"},
    {"producer": "ods", "source": "dc.subject.ods", "destination": "dc.subject.prd_ods",
     "condition": {"property": "probability", "operator": "gte", "threshold": 0.40}}
  ]
}
```

**Cambio incompatible en ImportEnrichments.** Revisar los perfiles de transformación primarios y secundarios que usen `ImportEnrichments`. La regla acepta únicamente `fields`, con un productor explícito por fila. El productor se compara por nombre exacto. Para copiar el mismo campo de dos productores, crear una fila para cada uno.

1. Sustituir `mappings` por `fields` y eliminar `fields[].property`. Conservar `condition.property`. Agrupar las filas de un mismo productor y origen en un mapeo por destino estructurado. Eliminar los destinos separados de probabilidad, ventaja y jurisdicción. Si el productor estaba vacío, elegir los productores cuyos datos deban copiarse.
2. Si el perfil de desarrollo contiene `groups`, revisar las condiciones y salidas del grupo. Una condición en `fields` sólo puede leer la misma ocurrencia. Si dos salidas debían publicarse juntas o una dependía de otro campo, definir el comportamiento deseado antes de reemplazar el grupo.
3. Eliminar las claves antiguas, también si están vacías. En el Admin se puede exportar el perfil, editar el JSON e importarlo con un nombre distinto. La importación crea otro perfil. Probar la regla con un registro conocido y, tras verificar el resultado, asignar el perfil corregido a las redes que usaban el anterior. Si se edita el perfil existente mediante la API, conservar los ID y el orden de las reglas.

Si quedan `fields[].property`, `mappings` o `groups`, incluso junto a `fields`, la importación, el guardado de la regla y su vista previa devuelven el error `ENRICHMENT_LEGACY_FORMAT`. Si el perfil ya estaba instalado, la validación termina con error antes de leer el primer registro. El mensaje identifica el perfil, la regla y las claves que hay que sustituir. La actualización conserva la configuración almacenada hasta que el operador la edite.
