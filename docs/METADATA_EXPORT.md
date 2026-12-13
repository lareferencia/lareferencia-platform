# Exportación de metadata para enriquecimientos

**Status:** current · **Last verified:** 2026-12-12

El shell exporta metadata original o procesada desde snapshots LGK para
clasificación y enriquecimiento externo. Usa el acrónimo de red, el ID del
catálogo original y el identifier OAI para preservar la relación con los
registros de origen.

Esta guía cubre perfiles disponibles y comandos. El contrato minucioso de los
archivos, JSON/XML, trazabilidad, manifiesto, índice SQLite y retorno de
enriquecimientos está en [Formato de intercambio](METADATA_EXCHANGE_FORMAT.md).

## Perfiles instalados

Los perfiles mantenidos están en
[`lareferencia-shell/config/exports/`](../lareferencia-shell/config/exports/README.md):

- `publications-v1.json`: ejemplo inicial de identificadores, dARK, títulos y
  abstracts.
- `common-full-metadata-v1.json`: metadata organizada en familias comunes, con
  valores XOAI directos y anidados, calificadores, extensiones identificadas por
  ruta y enlaces a los archivos del repositorio.
- `classification-embeddings-v1.json`: títulos, posibles resúmenes y keywords.
  Incluye descripciones sin calificar; pueden ser notas, afiliaciones u
  otros textos además de resúmenes.
- `bibliographic-roles-v1.json`: títulos, descripciones, keywords, tipos, afiliaciones y financiadores.
- `subjects-ford-v1.json`: selecciona registros con URI FORD de Argentina (BECyT) o Perú en sus materias y exporta todas las ocurrencias de títulos, descripciones y subjects.
- `licenses-v1.json`: la versión 1.2 recoge valores directos de `dc.rights` y
  anidados de `dc.rights.*` de hasta 300 puntos de código Unicode. Recorta espacios exteriores, excluye los prefijos de
  `info:eu-repo` y de los vocabularios COAR y deduplica por registro.

Los perfiles `publications` 1.1, `classification-embeddings` 2.1 y
`bibliographic-roles` 1.1 también recogen valores directos y anidados de los
campos que proyectan. Las rutas de instalación se conservan. Para reproducir
una exportación anterior, usá el `mapping.json` guardado en su paquete.

Para listar los JSON disponibles en el directorio de configuración:

```text
export-mapping-list
```

Por defecto lee `<config>/exports`; admite `--directory <path>`. Para validar o
inspeccionar una muestra:

```text
export-mapping-validate --mapping /config/exports/licenses-v1.json
export-metadata-preview --network RED_A --variant processed --mapping /config/exports/licenses-v1.json --limit 3
```

## Exportar

Selecciona exactamente una fuente con `--network <acronym>`, `--networks <lista>`
o `--all-networks`. Los acrónimos se resuelven exactamente. Ejemplo de
exportación conjunta de dos fuentes para clasificación y embeddings:

```text
export-metadata --networks RED_A,RED_B --variant processed --format jsonl --mapping /config/exports/classification-embeddings-v1.json --partition-by network --max-records 10000 --max-bytes 128MiB --compression gzip --output /exports
```

Ejemplo de licencias de una fuente para el pipeline de derechos:

```text
export-metadata --network RED_A --variant original --format jsonl --mapping /config/exports/licenses-v1.json --compression gzip --output /exports
```

Los formatos disponibles son XML, JSON y JSONL. JSON/JSONL requieren `--mapping`;
XML conserva la metadata XOAI y permite `--layout collection|per-record`.
La variante predeterminada es `processed`; el filtro `--valid-only` excluye
registros no válidos y requiere resultados de validación. Sin él se exportan
registros activos válidos e inválidos. La partición predeterminada es por red.

Cada ejecución crea un directorio `exp-<UUID>` nuevo. Los lotes predeterminados
son 10.000 registros o 128 MiB UTF-8 sin comprimir por archivo. GZIP es la
compresión predeterminada. Los límites y opciones completos se muestran con:

```text
help export-metadata
```

En modo no interactivo (comando pasado al ejecutable del shell) los
exit codes distinguen resultados: `COMPLETE` termina con 0, `PARTIAL` con 2
(por registros con error; el paquete y su `errors.jsonl` son consumibles
parcialmente) y `FAILED` con 1. El progreso se registra en el log cada 10.000
registros y por fuente, con su `exportId` para correlacionar.

## Exportar cambios desde un paquete anterior

Para obtener solo altas y modificaciones, pasá a `--since-export` el directorio
de la última exportación que procesaste correctamente. El shell compara su
índice con el LGK actual. El snapshot anterior puede haberse eliminado.

Para comenzar, exportá los originales de todos los registros activos de Uruguay.

```text
export-metadata --network UY --variant original --mapping config/exports/bibliographic-roles-v1.json --output /exports
```

En la siguiente ejecución, reemplazá `exp-ANTERIOR` por el directorio devuelto
por el comando anterior. Reutilizar su `mapping.json` conserva la versión exacta
del perfil aunque se haya actualizado el shell.

```text
export-metadata --network UY --variant original --mapping /exports/exp-ANTERIOR/mapping.json --since-export /exports/exp-ANTERIOR --output /exports
```

- La base debe ser una exportación v2 `COMPLETE` con las mismas redes, variante,
  filtro `--valid-only` y perfil. Si cambia la selección o el perfil, empezá con
  una exportación completa. Para XML omití `--mapping` en ambas ejecuciones.
- El exportador lee los índices completos y recupera XML solo para los
  candidatos que requieren evaluación. Un cambio del hash de la variante
  cuenta como modificación aunque el perfil produzca los mismos campos.
- Las partes de datos y `records.sqlite` corresponden al lote incremental.
  `inventory.sqlite` contiene la población actual en `inventory` y las bajas
  respecto de la base en `removed`. Revisá las bajas incluso cuando no se haya
  escrito ninguna parte de datos.
- Después de aplicar con éxito los cambios y las bajas, usá este nuevo
  directorio como base para la siguiente ejecución. Para comparar alcanza el
  último paquete. Para reconstruir el contenido acumulado conservá también
  los datos anteriores o el resultado consolidado por tu consumidor.

La sección [Inventario incremental](METADATA_EXCHANGE_FORMAT.md#61-inventario-incremental)
describe las consultas y los conteos de control.

## Lectura del paquete y garantías

Un paquete contiene `manifest.json`, `records.sqlite`, `errors.jsonl` y archivos
de datos. Para JSON se incluye la especificación usada como `mapping.json`.
Los registros JSON se mantienen compactos con `network`, `catalogId`,
`identifier`, `metadataHash` y `data`. El manifiesto describe variante,
snapshot, opciones y hashes de archivos; `records.sqlite` vincula cada intento
con estado, hash original y ubicación exacta. `errors.jsonl` contiene problemas
por registro; estos dejan el paquete en estado `PARTIAL`. Un fallo de
infraestructura deja `FAILED`. Para colecciones completas, consume solo paquetes
`COMPLETE` y verificá si el manifiesto declara `incremental` antes de interpretar
las partes como la colección completa.

El lector abre SQLite en modo de solo lectura inmutable (`mode=ro&immutable=1`)
y no ejecuta nuevas validaciones ni transformaciones. Si el catálogo o la base de
validación tienen un WAL no vacío, rechaza la exportación: hay que finalizar el
snapshot antes de reintentar, sin borrar manualmente el WAL. Fija los snapshots LGK al inicio y detecta cambios mientras
exporta. JSON no incluye los XML originales: recuperarlos requiere conservar el
almacén de metadata del snapshot. No se requieren migraciones PostgreSQL.

En Docker, configura `store.basepath` al almacén montado que contiene catálogos,
validaciones y metadata, y asegúrate de que los perfiles estén disponibles bajo
`<config>/exports`.

## Procesar un export completo

Tomá el directorio `exp-…` informado por el shell y comprobá que su manifiesto
indique `COMPLETE`. Conservá el paquete íntegro para que el procesador pueda
verificar los archivos y remontar los resultados al catálogo.

Desde la raíz de un checkout preparado con `githelper init` o del ZIP de
plataforma, instalá la versión incluida del módulo en un entorno virtual.
Usá Python 3.12 o posterior.

```sh
python3.12 -m venv .venv-metadata
. .venv-metadata/bin/activate
python -m pip install ./lareferencia-metadata-tools
```

- **Licencias.** Exportá metadata `original` con `licenses-v1.json`. Ejecutá
  `count-export-licenses "$EXPORT_DIR" --max-text-length 120` para obtener el
  inventario, o `run-rights-pipeline --network RED_A --export-dir "$EXPORT_DIR"`
  para publicar `enrichments.sqlite`. Para exportar y procesar en una sola
  operación, usá `run-rights-pipeline --network RED_A --shell-dir "$SHELL_DIR"`.
  [Guía de enriquecimientos](https://github.com/LA-Referencia-IOI/lareferencia-metadata-tools/blob/main/docs/METADATA_ENRICHMENT_PACKAGE.md)
- **Embeddings.** Exportá con `bibliographic-roles-v1.json` e instalá el
  extra `./lareferencia-metadata-tools[bibliographic]` para ejecutar
  `prepare-embedding-metadata --combine`. En la máquina de cálculo, instalá el
  extra `inference` de la misma revisión y ejecutá
  `compute-metadata-embeddings --format sqlite` para publicar
  `embeddings.sqlite`, o `--format jsonl` para obtener las partes JSONL
  comprimidas. `enrichments pack-vectors` permite obtener ambos formatos
  a partir de un único cálculo en JSONL sobre textos preparados.
  [Guía de embeddings](https://github.com/LA-Referencia-IOI/lareferencia-metadata-tools/blob/main/docs/EMBEDDING_METADATA.md)
- **Anotaciones FORD.** Con un export `subjects-ford-v1.json`, ejecutá
  `prepare-embedding-metadata --input "$EXPORT_DIR" --output "$OUTPUT_DIR" --models-dir "$MODELS_DIR" --annotation-profile ford-level2 --include-provenance`.
  Conserva títulos e idiomas, resúmenes y otras descripciones, todos los
  `subjects` originales y los códigos BECyT de segundo nivel en `subjectTerms`.
  `auto` elige este perfil para `subjects-ford`; los perfiles anteriores siguen
  usando la vista `bibliographic`. Esta vista FORD no se combina con `--combine`.
  [Contrato de perfiles de anotación](../lareferencia-metadata-tools/docs/EMBEDDING_METADATA.md#annotation-profiles-and-ford-subjects)
