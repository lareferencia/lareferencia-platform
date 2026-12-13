# Verificar un registro

1. Anotar red, cosecha, ID de catálogo, identificador OAI y huella Solr. Verificar SQLite, salida de la regla y XOAI publicado del mismo registro. Para OAI-PMH consultar primero `ListMetadataFormats` y usar el identificador público y un formato que preserve los calificadores. Un formato simplificado puede perderlos.
2. Ejecutar el XSLT instalado con Saxon compatible y el parámetro `fingerprint` del documento. Por ejemplo, desde el directorio de crosswalks, con rutas definidas para Saxon HE y el XOAI local:

```sh
java -cp "$SAXON_JAR" net.sf.saxon.Transform "-s:$XOAI" -xsl:xoai2vufind5lr.xsl "fingerprint=$SOLR_ID"
```

3. Comparar XML Solr con y sin ramas reservadas. `topic` y `allfields` deben coincidir, incluso si Solr no almacena `allfields`. Probar también descripciones de igual longitud, duplicados, una nota de depósito y un párrafo largo en segundo lugar. Confirmar la separación en el valor XML decodificado.
4. Consultar el schema efectivo con `includeDynamic=true&showDefaults=true` y verificar indexación, almacenamiento, multivalor y tipo. Tras indexar en el entorno solicitado, consultar el documento:

```sh
curl -fsSG "$CORE/select" --data-urlencode "q=*:*" --data-urlencode 'fq={!term f=id}'"$SOLR_ID" --data-urlencode 'fl=id,topic,description,prd_*,enr_*' --data-urlencode 'rows=1' --data-urlencode 'wt=json'
```

5. Comparar los cuatro puntajes con la edición admitiendo redondeo FLOAT32. Por cada campo presente agregar un segundo `fq` de rango que incluya el valor y luego uno que lo excluya. Comprobar valores faltantes sin convertirlos en cero. Verificar facetas y códigos en el frontend por separado.

## Alcance

Cambio en SQLite o mapeos → validar y comprobar XOAI antes de indexar. Cambio exclusivo de XSLT → reindexar desde XOAI. Para actualizar documentos intactos usar indexación completa de la red, que reemplaza su contenido en el destino. Confirmar red, alcance y core de escritura antes de lanzarla. Para volver al perfil estándar restaurar el worker y reindexar. Consultar `docs/INDEXING_RESULTS.md` para recuperación.
