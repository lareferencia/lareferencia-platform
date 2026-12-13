# Idiomas, códigos y confianza

## Configuración efectiva

Integrar `local/config/vufind/facets.ini` en `$VUFIND_LOCAL_DIR/config/vufind/facets.ini` respetando las demás secciones y preferencias locales. Revisar `translated_facets`, `orFacets`, `collapsedFacets` y la configuración avanzada por separado. Comprobar los valores efectivos de la instalación.

```ini
[LRRecord]
show_field = true
medium_min = 0.30
high_above = 0.60
```

`show_field` afecta a la ficha. Si se omite, revisar la visibilidad de la faceta de disciplina que usa el tema como respaldo. Probar el caso ficha habilitada con faceta desactivada. La faceta de área usa `prd_ford_area_str_mv`, independientemente de `enr_ford_area_str_mv`. Licencia usa `enr_license_l1_str_mv`.

## Verificación de confianza

Aplicar `lrThresholds` y `lrLevel` a los puntajes `_prob_f` de área y disciplina por separado. Comparar antes de redondear. Los márgenes `_adv_f` quedan disponibles para análisis. La configuración de presentación no filtra documentos.

| Entrada con valores predeterminados | Resultado |
|---|---|
| 0 o 0.2999 | Baja |
| 0.30 o 0.60 | Media |
| 0.6001 o 1 | Alta |
| Ausente o inválida | Conservar el código disponible sin indicador |

Exigir `0 < medium_min < high_above < 1`. Si falla, recuperar ambos valores predeterminados. Mostrar el nivel con texto además de color. Describir el puntaje del modelo sin atribuirle una precisión calibrada. Revisar la metodología localizada en `templates/content/ford.phtml` cuando cambie el modelo.

## Auditar vocabularios

1. Instalar el dominio separado `local/languages/LREnrich/` en `$VUFIND_LOCAL_DIR/languages/LREnrich/` respetando mayúsculas. Revisar `es.ini`, `en.ini`, `pt-br.ini` y `pt.ini`. Un enlace al directorio del tema no instala estos archivos.
2. Comparar las claves de cada archivo con la taxonomía FORD de la versión del productor y los códigos emitidos por rights. Tratar códigos con puntos como cadenas. Detectar faltantes, duplicados y traducciones vacías. La igualdad entre idiomas no detecta un código ausente en todos.
3. Comprobar etiquetas de interfaz, ayudas, nombres de las seis áreas y todas las disciplinas del vocabulario, códigos de licencia y textos metodológicos. Verificar que se traduce la etiqueta visible y la URL conserva el valor indexado. Probar un código desconocido y revisar la presentación de respaldo.
4. Abrir resultados, filtros activos, ficha y metodología en español, inglés y portugués. Confirmar que el cambio de idioma mantiene el registro y las selecciones.
