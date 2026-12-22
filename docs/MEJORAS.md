# Mejoras pendientes

## C.1.5 — Separar las políticas de legacy y Flowable en Admin y XLSX

**Parcialmente resuelto en C.1.6.** La exportación XLSX compartida ya filtra
por motor. Siguen pendientes el listado de Admin y la decisión sobre claves
duplicadas en archivos antiguos o editados manualmente.

Al cambiar `workflow.engine`, una fuente puede conservar políticas de ambos
motores. La ejecución y el guardado individual consultan el motor activo, pero
`NetworkActionConfigurationService.list(network)` recupera todas las políticas
de la fuente. Esto afecta a `GET /api/v5/networks/{id}/actions`. El exportador XLSX
filtra el resultado antes de generar `actionsJson`.

### Casos reproducidos en memoria antes de C.1.6

- Con `HARVESTING_ACTION` de legacy y `networkProcessing` de Flowable, Admin
  lista ambas acciones. Al validar el propio XLSX exportado, cada motor rechaza
  la clave del otro y se bloquea la importación completa.
- Si dos acciones personalizadas comparten una clave, el XLSX pierde la distinción
  entre motores. Si ambas configuraciones pasan la validación, la última entrada
  sobrescribe la política del motor activo. En las definiciones XML y BPMN
  distribuidas al momento de la revisión no se encontraron claves coincidentes.

### Alternativas para retomar la revisión

- **A.** Filtrar por fuente y motor activo en la consulta compartida por Admin
  y la exportación. Conservar en la base las políticas del motor inactivo.
- **B.** Añadir a la opción A el rechazo de claves duplicadas dentro del
  `actionsJson` de una misma fuente antes de guardar. Informar fila, fuente y
  clave. Esto cambia la aceptación de planillas antiguas con duplicados.
- **C.** Incluir el motor en el formato XLSX si se necesita intercambiar
  configuraciones de ambos motores. Requiere definir la compatibilidad con
  planillas anteriores.

Al retomar, verificar la exportación y reimportación con cada motor activo,
el cambio de motor y la vuelta al original, y el tratamiento de archivos
mixtos antiguos. Las opciones A y B mantienen el formato XLSX actual, que
no identifica el motor de origen de una clave aislada.

## D.1.4.2 — Traducciones encadenadas y circulares por diccionario

**Pendiente en Core Lib.** `FieldContentTranslateRule` actualiza el recuento
de valores del destino mientras recorre el origen. Con reemplazo activado,
origen y destino iguales y las equivalencias `A → B`, `B → C`, las entradas
`A, B` producen `C`, mientras que `B, A` producen `C, B`. Con `A → B`,
`B → A`, las entradas `A, B` producen solo `A`.

El sufijo `:value` limita la búsqueda de duplicados al destino exacto, pero
no resuelve esta dependencia del orden. Antes de cambiar el motor, decidir
si cada traducción debe operar sobre los valores iniciales o sobre el
resultado de las anteriores. Comparar ambos comportamientos con perfiles
existentes y probar cadenas, ciclos y traducciones de identidad.

## D.1.4.3 — Duplicados en expresiones regulares y traducciones prioritarias

**Pendiente en Core Lib.** `RegexTranslateRule` y
`FieldContentPriorityTranslateRule` comprueban los textos del origen y los
resultados agregados en la ejecución actual. El sufijo `:value` en el destino
no cambia esa comprobación. Se reprodujeron estos casos con origen y destino
independientes y la equivalencia `A → B`.

| Origen | Destino inicial | Resultado observado |
|---|---|---|
| `A, B` | Vacío | El valor `B` del origen impide escribirlo en el destino. |
| `A` | `B` | El destino queda con `B, B`. |
| `A` | Vacío | Si se conserva el original, una segunda ejecución sobre el mismo XML vuelve a agregar `B`. |

Cuando `A` y `C` se traducen a `B` con eliminación del original, la primera
ejecución puede dejar `C` en el origen. La segunda elimina `C` y duplica `B`.

Antes de cambiar el contrato, revisar qué debe pasar con el original si el
destino ya contiene el resultado y si la primera coincidencia consume la
prioridad en ese caso. Probar también selectores que se solapan, coincidencias
sin cambio de texto y expresiones sin coincidencia. Una expresión que no
coincide devuelve el texto original mediante `replaceFirst`, por lo que
consultar solo el destino podría copiar valores no seleccionados.

La [plantilla dARK L1 XOAI](VALIDACION_COMPATIBILIDAD.md#extracción-del-año-en-dark-l1-xoai)
resuelve la extracción de años con `SelectFieldValuesRule`. El comportamiento
general de las dos reglas y las copias guardadas se conserva.
