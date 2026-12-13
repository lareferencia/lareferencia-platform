> Archived verification procedure. Use disposable test data and check the current configuration before running it. [Current guides](../../DOCUMENTATION_INDEX.md)

# Cosecha, cancelación y acciones por lote

## Cómo repetir

1. Con el PostgreSQL de desarrollo detenido, copiar a un directorio temporal el clúster `Docker/volume/dev/lareferencia-dev/lareferencia/postgres/data/pgdata` y las carpetas `config` y `data` de `lrharvester-app` del mismo volumen. Iniciar PostgreSQL 14 con el clúster copiado, en un puerto local. En esa copia poner a nulo `network.schedulecronexpression` y preparar una cuenta ADMIN temporal.
2. Compilar los módulos del workspace y servir el bundle de admin-web desde `frontend.admin-static-directory`. La instalación probada usó la configuración copiada, `workflow.engine=legacy`, `actions.beans.filename=actions.xml`, ambos datasources apuntando al PostgreSQL temporal y `store.basepath` apuntando a la copia de `data`. Spring y Chrome se ejecutaron en el mismo equipo. El puerto de Spring y el proveedor OAI de la prueba escucharon en loopback. Para HTTP local se desactivaron los indicadores de cookie segura en la copia.
3. Con Chrome y Playwright para Python instalados, ejecutar desde plataforma el comando siguiente. La prueba solicita la contraseña del administrador o la lee de `ADMIN_TEST_PASSWORD`. Crea tres redes con prefijo aleatorio, sus snapshots y una excepción a la configuración de acciones en la segunda red. Usar la ruta absoluta al almacén de esta instalación. La prueba deja estos datos en la copia para inspección.

```sh
python3 testing/admin-ui/verificar_cosecha.py \
  "http://127.0.0.1:${PUERTO_ADMIN}" "${USUARIO_ADMIN_PRUEBA}" "${COPIA_DATA}"
```

El script sirve `Identify` y `ListRecords` sobre HTTP, incluyendo los tokens de reanudación. Las altas, confirmaciones, cancelación y envíos por lote se hacen con controles de la interfaz en español. Solo la preparación de la acción deshabilitada usa un PUT directo autenticado. [Indexación del buscador](ADMIN_UI_INDEXACION.md) [Registros OAI de entrada](../../../testing/oai-incremental/fixtures/oai-dc/baseline) · [Seguimiento general](ADMIN_UI_VERIFICACION.md)

## Regresiones automatizadas

```sh
mvn -Plareferencia -pl lareferencia-lrharvester-app -am -Dno-frontends \
  -Dtest=ApiV5TaskAdmissionTest,TaskManagerTest,HarvestingLifecycleTest \
  -Dsurefire.failIfNoSpecifiedTests=false test

cd lareferencia-lrharvester-admin-web
./node/node node_modules/typescript/bin/tsc -b --pretty false
./node/node node_modules/vite/bin/vite.js build
./node/node node_modules/vitest/vitest.mjs run
```
