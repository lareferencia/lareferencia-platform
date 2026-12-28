---
name: lareferencia-vufind-indexing
description: Transformar XOAI a Solr en LA Referencia con XSLT vufind5, vufind5lr e IBICT. Usar al depurar campos prd_ y enr_, facetas, puntajes FORD y ODS, topic, allfields, descripciones múltiples o reindexación bibliográfica.
---

# Indexación bibliográfica de VuFind

Al cambiar filtros, destinos o parámetros de salida de un perfil, informar qué fuentes pueden requerir una reindexación completa. El administrador decide cuándo ejecutarla. Consultar antes de incorporar una reconstrucción automática o guardar una huella de configuración.

1. Identificar red, formato de almacenamiento, worker, `targetSchemaName`, `solrUrl` y core efectivos. Los parámetros guardados en Admin prevalecen sobre Spring. Comprobar qué otras redes usan el worker.
2. Obtener el XOAI publicado de un registro válido y activo. Si falta un valor, rastrear la edición y la validación con `lareferencia-metadata-enrichment`.
3. Consultar [perfiles y contrato de campos](references/crosswalks.md) antes de modificar el XSLT o el esquema. El contrato de campos RC7 y la configuración de Solr se mantienen en `docs/VUFIND5LR.md` de la plataforma.
4. Seguir la [verificación por registro](references/verification.md) antes de extender una prueba a una red. Para identificar el core efectivo, consultar la tabla de destinos en la referencia de verificación. Para vectores usar `vufind_semantic_config`. Si Solr devuelve el dato correcto, continuar con `lareferencia-vufind`.

Informar formato, perfil, documento, etapa comprobada, diferencias y alcance pendiente de reindexación. Distinguir una transformación local de una ejecución del worker.
