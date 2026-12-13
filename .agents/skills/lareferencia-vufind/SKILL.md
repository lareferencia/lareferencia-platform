---
name: lareferencia-vufind
description: Desarrollar, probar y desplegar el frontend VuFind de LA Referencia. Usar para RecordDriver, tema la-referencia, ficha bibliográfica, resultados, facetas, traducciones, licencias, confianza FORD, metodología y PR coordinados de código y tema.
---

# VuFind de LA Referencia

1. Localizar los repositorios externos `vufind` y `vufind-themes`, sus ramas, la aplicación activa, tema, configuración local y core. Distinguir producción, Docker y maqueta. Identificar qué buscador está en alcance si hay varias instalaciones.
2. Comparar un documento Solr real con el valor que entrega el driver. Si falta en el índice usar `lareferencia-vufind-indexing`. Para vectores, consultar `vufind_semantic_config`.
3. Revisar [código, tema y presentación](references/frontend.md) y [traducciones y confianza](references/localization.md) según el cambio. Usar como fuentes las guías `module/LAReferencia/README.md` y `docs/enrichments/README.md` de las revisiones en uso.
4. Seguir [pruebas e integración](references/integration.md). Entregar evidencia del flujo solicitado con registro, idioma, vista y entorno identificados. Informar por separado cambios locales, PR, despliegue y verificación pública.
