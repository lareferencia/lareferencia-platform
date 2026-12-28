# Indexación de enriquecimientos con VuFind 5 LR

## Elección del perfil

El perfil predeterminado `vufind5` conserva la salida bibliográfica de la distribución. Para fuentes con formato de almacenamiento `xoai` y un core preparado para puntuaciones, seleccionar `vufind5lr`. Este perfil importa `xoai2vufind5.xsl` y añade el tratamiento de los calificadores reservados. La variante IBICT mantiene su configuración. La ruta `xoai_openaire` tiene otra estructura y requiere su propia transformación. Revisar los formatos de todas las fuentes que usan el mismo worker antes de activarlo globalmente.

En los tres perfiles de VuFind 5, un identificador local directo en
`dc.identifier` se incluye en `identifier_str_mv` igual que en
`dc.identifier.none`. Las URL HTTP y HTTPS se publican en `url`.
IBICT también incorpora `dc.source` directo en `source_reference_txt_mv`.
Para recuperar estos campos en documentos existentes, reindexar por completo
las fuentes afectadas. Se mantiene el esquema Solr actual.

## Preparación del XOAI

Instalar la edición de cada red en `<store>/<red>/enrichments/enrichments.sqlite`. En el transformador del perfil de validación configurar ImportEnrichments. La regla busca las ocurrencias por `catalog_id` y escribe los destinos en el XOAI publicado. El indexador lee esa versión para cada registro válido y activo. La identidad Solr sigue siendo la huella de la red y del registro. [Guía de validación](VALIDACION_COMPATIBILIDAD.md#enriquecimientos-sqlite)

ImportEnrichments conserva las propiedades escalares de cada ocurrencia junto a `value`. Configurar cada destino una sola vez. La columna de propiedad indica qué dato lee el XSLT de esa ocurrencia. El perfil también admite el XOAI anterior con calificadores planos para las métricas FORD (`prd_ford_area_prob`, `prd_ford_area_adv`, `prd_ford_field_prob`, `prd_ford_field_adv`) y la jurisdicción (`enr_jurisdiction`). Cuando coexisten ambas formas, tiene prioridad la propiedad estructurada de cada métrica o jurisdicción.

| Productor | Origen | Propiedad JSON | Destino XOAI | Campo Solr |
|---|---|---|---|---|
| ford | dc.subject.ford_predicted_area | value | dc.subject.prd_ford_area | prd_ford_area_str_mv |
| ford | dc.subject.ford_predicted_area | probability | dc.subject.prd_ford_area | prd_ford_area_prob_f |
| ford | dc.subject.ford_predicted_area | advantage | dc.subject.prd_ford_area | prd_ford_area_adv_f |
| ford | dc.subject.ford_field | value | dc.subject.prd_ford_field | prd_ford_field_str_mv |
| ford | dc.subject.ford_field | probability | dc.subject.prd_ford_field | prd_ford_field_prob_f |
| ford | dc.subject.ford_field | advantage | dc.subject.prd_ford_field | prd_ford_field_adv_f |
| ford | dc.subject.ford_parent_area | value | dc.subject.enr_ford_area | enr_ford_area_str_mv |
| ods | dc.subject.ods | value | dc.subject.prd_ods | prd_ods_str_mv |
| ods | dc.subject.ods | value y probability | dc.subject.prd_ods | prd_ods_prob_str_mv |
| rights | dc.rights.license_l1 | value | dc.rights.enr_license_l1 | enr_license_l1_str_mv |
| rights | dc.rights.license_l2 | value | dc.rights.enr_license_l2 | enr_license_l2_str_mv |
| rights | dc.rights.license_l2 | jurisdiction | dc.rights.enr_license_l2 | enr_jurisdiction_str_mv |
| rights | dc.rights.copyright | value | dc.rights.enr_copyright | enr_copyright_str_mv |

Los códigos `RE_` de RightsStatements.org se separan de las licencias al indexar L1 y L2 en `enr_rights_statement_str_mv` y `enr_rights_statement_l2_str_mv`, respectivamente. Cada documento con un aviso en `enr_copyright_str_mv` recibe además `enr_has_copyright_str_mv=copyright_present`. Cuando falta una licencia L1 tras separar los códigos de RightsStatements, el perfil emite `NO_LICENSE` en `enr_license_l1_str_mv`, incluso para registros pendientes de evaluación. Para contar licencias identificadas, excluir ese valor. La faceta Copyright se puede combinar con cualquiera de las otras dos. Reindexar los documentos existentes para aplicar la separación.

Usar `prd_` para predicciones y `enr_` para valores derivados o normalizados. El área predicha y el área derivada de la disciplina pueden diferir. El XSLT reconoce el tercer nivel de `dc.elemento.calificador` y agrupa por calificador en todo el registro. Elegir nombres únicos entre elementos para evitar mezclar conceptos. Las ramas reservadas se excluyen de la extracción de materias y del texto general. Las materias originales se conservan incluso si coinciden con algún código.

Los códigos se guardan como cadenas multivaluadas distintas, sin blancos vacíos. Los cuatro campos Solr de FORD terminados en `_prob_f` y `_adv_f` son numéricos y admiten un valor por nivel y métrica. Se descartan valores fuera de [0, 1] y entradas inválidas. Con dos puntuaciones válidas distintas para el mismo campo se omite la puntuación ambigua. Una puntuación ausente queda sin campo. El modelo supone una predicción por nivel. Para predicciones múltiples, listas paralelas de códigos y puntuaciones perderían la asociación.

`probability` es el puntaje de la clase elegida, sin calibración como probabilidad de acierto. `advantage` mide la diferencia con la segunda clase. Los umbrales de ImportEnrichments afectan al XOAI publicado y a sus demás consumidores. Los filtros de consulta solo afectan a los resultados de esa consulta.

## Predicciones multietiqueta

Para los calificadores `prd_*` distintos de los dos niveles FORD, el perfil guarda códigos en `<calificador>_str_mv` y pares de la misma ocurrencia en `<calificador>_prob_str_mv`. El carácter `|` se reserva como separador. Una ocurrencia necesita un solo código sin ese carácter y un puntaje válido sin ambigüedad entre 0 y 1 para emitir el par. Los códigos se conservan aunque falte el puntaje.

Ejemplo de Colombia 4201 con corte 0,30 en ImportEnrichments

```json
{
  "prd_ods_str_mv": ["ODS-04", "ODS-16"],
  "prd_ods_prob_str_mv": ["ODS-04|0.8114897922369497", "ODS-16|0.38051600533909163"]
}
```

Con corte 0,40 queda únicamente ODS-04 y su par. La faceta usa `prd_ods_str_mv` y cuenta documentos por objetivo. Un documento puede contribuir a varios recuentos. La ficha busca los pares por código sin depender del orden. Si faltan pares o hay puntajes contradictorios para el mismo código, muestra el nombre sin porcentaje. El campo de pares sirve para presentación y carece de filtros de rango numérico. Para recuperar puntajes de snapshots antiguos hace falta volver a validar desde un SQLite que los contenga y reindexar.

## Esquema y activación

1. Consultar `<core>/schema?wt=json`. Comprobar `*_str_mv` de tipo string, indexado, almacenado y multivaluado. Si faltan los campos decimales, respaldar el esquema y añadir estas declaraciones en las secciones de tipos y campos correspondientes. En un esquema administrado usar la API de esquema equivalente.

   ```xml
   <fieldType name="pfloat" class="solr.FloatPointField" docValues="true"/>
   <dynamicField name="*_f" type="pfloat" indexed="true" stored="true" multiValued="false"/>
   ```

2. Para esquema clásico, recargar el core y comprobar las definiciones activas. Verificar que la consulta por rango funciona antes de cambiar el worker.
3. Instalar juntos `config/beans/mdformats.xml`, `config/mdfcrosswalks/xoai2vufind5.xsl` y `config/mdfcrosswalks/xoai2vufind5lr.xsl`. Respetar las personalizaciones de la instalación. Reiniciar el cosechador para cargar los beans.
4. En Admin → Acciones → Configuraciones de workers → Indexación del buscador → Parámetros, comprobar `solrUrl` y asignar `targetSchemaName` a `vufind5lr`. El valor persistido prevalece sobre el de Spring. El cambio se aplica a nuevas ejecuciones de todas las redes de ese worker. Revisar por separado los destinos de indexación semántica.
5. Si cambió el mapeo, validar primero y comprobar el XOAI publicado. Para aplicar el nuevo XSLT a documentos existentes usar una indexación completa de la red. Una pasada incremental puede omitir registros intactos. La indexación completa reemplaza los documentos de esa red. Coordinar la ejecución con las demás tareas.

## Verificación y reversión

Consultar `<core>/select` con los parámetros siguientes, codificados como parámetros HTTP. Sustituir la red y el umbral según la prueba.

```text
q=network_acronym_str:UY
fq=prd_ford_area_prob_f:[0.60 TO *]
fl=id,topic,prd_*,enr_*
rows=5
```

Comparar los cuatro valores con el SQLite de la misma edición, admitiendo el redondeo de Float32. Probar límites que incluyan y excluyan el mismo registro. Para verificar `allfields`, comparar los documentos XML generados con y sin los calificadores reservados, ya que el core puede tener ese campo sin almacenamiento. Las facetas y etiquetas visibles se configuran aparte en VuFind.

Para volver al perfil estándar seleccionar `vufind5` y reindexar las redes afectadas. Mantener el esquema ampliado mientras haya documentos con campos numéricos. Restaurar los archivos de configuración respaldados si se requiere revertir también la instalación del perfil.
