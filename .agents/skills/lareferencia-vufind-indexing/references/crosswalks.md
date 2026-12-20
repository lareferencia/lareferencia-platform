# Perfiles y contrato de campos

Desde `lareferencia-lrharvester-app/config/` revisar `beans/mdformats.xml` y `mdfcrosswalks/`. Confirmar los archivos realmente instalados, incluidas personalizaciones y montajes.

| Transformación | Alcance |
|---|---|
| `xoai2vufind5.xsl` | Base bibliográfica compatible con la distribución estándar |
| `xoai2vufind5lr.xsl` | Extensión optativa de la base para enriquecimientos y puntajes |
| `xoai2vufind5_ibict.xsl` | Variante IBICT con sus propias personalizaciones |

Verificar las tres salidas al tocar la base. `xoai_openaire` requiere su propia transformación. Revisar formatos antes de cambiar un worker compartido.

## Contrato LR

Reservar el tercer nivel de `dc.elemento.calificador` para `prd_` (predicción) o `enr_` (normalización o derivación). El agrupamiento usa el calificador a través de elementos. Elegir nombres únicos. Mantener estas ramas fuera de `topic` y `allfields` sin quitar materias originales de igual texto.

- Guardar códigos distintos como `*_str_mv`. Mantener separados `prd_ford_area_str_mv` (área predicha), `prd_ford_field_str_mv` (disciplina) y `enr_ford_area_str_mv` (área derivada de la disciplina, sin puntaje).
- Las cuatro combinaciones `prd_ford_{area,field}_{prob,adv}_f` usan `*_f` de tipo `pfloat`, un valor por campo. Solo estos cuatro calificadores tienen ese tratamiento. Verificar los tipos efectivos antes de activar LR. Mantener el perfil estándar disponible para instalaciones sin estos tipos.
- `probability` mide el puntaje de la clase elegida y `advantage` su margen sobre la segunda. Admitir cero y uno. Omitir entradas inválidas y puntuaciones ambiguas con varios valores válidos distintos. Las listas paralelas pierden la asociación en modelos con múltiples predicciones.
- Para ODS, conservar cada código y su puntaje en la misma ocurrencia XOAI. Solr recibe códigos en `prd_ods_str_mv` y pares `código|puntaje` en `prd_ods_prob_str_mv`. La faceta usa los códigos. La ficha recupera el puntaje por código.
- Para `rights` comprobar `enr_license_l1_str_mv`, `enr_license_l2_str_mv`, `enr_jurisdiction_str_mv` y `enr_copyright_str_mv` cuando existan datos.

## Descripciones comunes

Conservar valores simples y calificados de `dc.description`. Normalizar, eliminar vacíos y duplicados, excluir procedencia, ramas reservadas y prefijos administrativos reconocidos. El filtro por prefijo es heurístico. Comprobar ejemplos del repositorio antes de ampliarlo.

En `description` emitir una cadena, longitud descendente estable, con dos saltos LF entre valores. En `allfields` conservar el orden de origen de los textos utilizables. La longitud no expresa preferencia de idioma. La ficha y el listado deben respetar la línea en blanco.
