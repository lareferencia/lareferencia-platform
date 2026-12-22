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
