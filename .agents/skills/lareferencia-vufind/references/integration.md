# Pruebas y entrega

## Comprobaciones locales

Definir `VF` y `THEME` como raíces de los dos repositorios. Revisar las dependencias y argumentos en la revisión elegida. Ejecutar dentro de un entorno compatible con el PHP de VuFind.

```sh
php "$VF/module/LAReferencia/tests/record-data.php"
php "$THEME/tests/enrichments/driver.php" "$VF" "$THEME"
for f in "$THEME"/themes/la-referencia/js/lr-*.js; do node --check "$f" || exit 1; done
```

Para pruebas HTTP revisar primero host, IDs, filtros y recuentos en `tests/enrichments/check-results.py` y `check-records.py`. Esas pruebas se escribieron para un conjunto local de Uruguay. Con otra muestra adaptar las expectativas de prueba al conjunto verificado. Cuando coincidan:

```sh
python3 "$THEME/tests/enrichments/check-results.py" "$THEME"
python3 "$THEME/tests/enrichments/check-records.py"
```

Usar `lareferencia-docker-dev` para comprobar puertos y montajes. Probar datos completos, ausentes, resúmenes bilingües y límites de confianza. Verificar ambas vistas, facetas, ficha y metodología en los tres idiomas. Abrir las capturas guardadas para comprobar que muestran el contenido solicitado.

## Integración y despliegue

1. Identificar revisiones compatibles en ambos repositorios. Verificar las funciones del driver antes de habilitar sus plantillas. Revisar métodos de respaldo de la versión instalada. Integrar archivos del tema, configuración y dominio de idiomas preservando cambios del sitio.
2. Confirmar qué aplicación sirve cada URL y qué recursos están activos. Si corresponde al despliegue solicitado, invalidar únicamente las cachés afectadas. Revisar CSS y JS realmente entregados y la respuesta PHP. Un cambio de traducción o umbrales visuales no requiere reindexación.
3. Probar con el mismo documento local y público cuando se solicite producción. Conservar el par de revisiones anterior y la configuración previa como referencia para revertir. Documentar aparte cualquier operación sobre el índice.
4. Para entregas al equipo, usar `lareferencia-features`. Incluir en inglés requisitos, archivos fuera del tema, instalación, migración, pruebas, limitaciones y reversión. Para un paquete de parches, verificar aplicación sobre las bases declaradas, capturas y sumas de comprobación. Revisar los PR históricos [código 4](https://github.com/LA-Referencia-IOI/vufind/pull/4) y [tema 1](https://github.com/LA-Referencia-IOI/vufind-themes/pull/1) como antecedentes. Confirmar siempre las ramas y revisiones actuales.
