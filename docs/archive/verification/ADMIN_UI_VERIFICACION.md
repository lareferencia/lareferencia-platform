> Archived verification procedure. Use disposable test data and check the current configuration before running it. [Current guides](../../DOCUMENTATION_INDEX.md)

# Verificación funcional del admin

## Cómo repetir las pruebas

En el módulo admin-web, con las dependencias de su lock instaladas y el Node preparado por Maven, ejecutar:

```sh
./node/node node_modules/typescript/bin/tsc -b --pretty false
./node/node node_modules/vite/bin/vite.js build
./node/node node_modules/vitest/vitest.mjs run
```

Las regresiones específicas se encuentran en [diagnóstico](../../../lareferencia-lrharvester-admin-web/src/features/diagnostics/DiagnosticsPage.test.tsx), [sesión](../../../lareferencia-lrharvester-admin-web/src/auth/session-expiration.test.tsx) y [listado de redes](../../../lareferencia-lrharvester-admin-web/src/features/networks/NetworkListPage.test.tsx).

Desde plataforma, usar un **PostgreSQL de pruebas vacío y desechable** para la suite Java. Las pruebas de tags crean y eliminan esquema. El runner espera la cuenta `postgres` y la contraseña de fixture `indexing-test`. La base de la suite es independiente de la copia de datos del navegador.

```sh
mvn -Plareferencia -pl lareferencia-lrharvester-app -am -Dno-frontends \
  '-Dtest=ApiV5*,HistoricalValidationReportTest,IncrementalValidationLifecycleTest,ValidationStatisticsSQLiteReadTest,LocalAuthorizationServiceRoleTest,WebSecurityConfigTest' \
  -Dsurefire.failIfNoSpecifiedTests=false \
  "-Dindexing.test.jdbc-url=jdbc:postgresql://127.0.0.1:${PUERTO_PG_TEST}/indexing_test" test
```

La selección comprende consultas sobre SQLite real, controladores MockMvc, autorización y los filtros de tags sobre PostgreSQL. Para repetir la prueba funcional del informe, servir el bundle compilado junto con la API v5 de una copia con los datos que requiere el script, con su configuración de idioma español, Chrome y Playwright para Python:

```sh
python3 testing/admin-ui/verificar_diagnostico.py "http://127.0.0.1:${PUERTO_ADMIN}" "${USUARIO_ADMIN_PRUEBA}"
```

La prueba solicita la contraseña por terminal o lee `ADMIN_TEST_PASSWORD`. Verifica peticiones, respuestas, datos renderizados, recarga y recuperación de un 503 simulado en el navegador. Usa los IDs y cifras de esta copia. [Prueba de navegador](../../../testing/admin-ui/verificar_diagnostico.py)
