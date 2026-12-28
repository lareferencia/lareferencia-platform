# Código y presentación

## Seguir un valor

- En `vufind/module/LAReferencia/src/LAReferencia/RecordDriver/LAReferenciaSolrDefault.php` revisar `getLrBibliography()` y `getLrEnrichments($publishField)`. Comprobar la clase realmente cargada. Conservar el comportamiento de otros drivers y colecciones.
- En `vufind-themes/themes/la-referencia/` seguir `templates/RecordDriver/DefaultRecord/` para `core.phtml`, `bibliography.phtml`, `result-list.phtml` y `lr-result.phtml`. Para filtros revisar `templates/Recommend/SideFacets.phtml` y sus parciales. Comprobar los recursos `css/lr-record.css`, `css/lr-results.css` y los JS homónimos mediante el gestor de recursos.
- Tratar metadatos como texto no confiable. Escapar cada contexto, comprobar URLs HTTP(S) y conservar el mecanismo nativo de enlaces, rutas y acciones.

## Ficha

Mantener una jerarquía bibliográfica sobria, sans serif, títulos contenidos y separación por espacio y peso. Revisar títulos largos y pantallas estrechas. Conservar herramientas, autores, tipo, año, idioma, institución, repositorio, acceso, identificadores copiables y palabras clave. Dejar las métricas en el lateral. Omitir filas vacías.

Agrupar licencias, área predicha y disciplina habilitada en **Metadatos enriquecidos**. Conservar la atribución breve al modelo y el enlace a `/Content/ford`. La jurisdicción proviene de la licencia. Verificar la fuente antes de afirmar condiciones de uso.

Para el resumen respetar el orden del índice. Conservar los párrafos utilizables distintos, quitar marcas y notas reconocidas y recurrir a `summary` si no queda descripción. Comprobar `white-space: pre-line` en ficha, pestaña Descripción y listado. Revisar expandir y contraer. Si Solr solo contiene un texto, revisar XOAI y XSLT antes de tocar CSS.

## Resultados

Verificar vista bibliográfica por defecto en sesión limpia y vista compacta seleccionable. Conservar acciones, orden, paginación y filtros activos al cambiar de vista. Probar quitar un filtro y restablecer todos. Revisar facetas extensas, recuentos, selección OR dentro de cada faceta configurada y combinación entre facetas. Mantener el deslizador y las entradas de años sincronizados.

Usar textos breves. Abrir la guía de licencias con el botón de información junto al título. Verificar nombre accesible, teclado, estado expandido y que el botón no cierre accidentalmente la faceta. Mantener separadas las materias originales y las predicciones.
