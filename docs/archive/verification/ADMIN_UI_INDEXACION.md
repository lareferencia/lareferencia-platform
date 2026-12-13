> Archived verification procedure. Use disposable test data and check the current configuration before running it. [Current guides](../../DOCUMENTATION_INDEX.md)

# Verificar la indexación en Solr

## Reproducción sobre otra copia

1. Seguir la preparación de PostgreSQL, configuración, almacén, usuario ADMIN temporal y bundle del admin descrita en el ensayo de cosecha. Copiar el clúster con el PostgreSQL de origen detenido e iniciar el backend con ambos datasources y el almacén de la copia. Desactivar los cron en ella. [Preparación](ADMIN_UI_OPERACIONES.md#cómo-repetir)
2. Construir la imagen con el Dockerfile y los cores ya preparados en `Docker/solr`. Iniciar un contenedor nuevo, con puerto publicado en loopback y almacenamiento Solr nuevo. Por ejemplo, desde la raíz del proyecto y con un nombre libre:

   ```sh
   docker build -f Docker/solr/Dockerfile -t lr-solr-prueba:local .
   docker run -d --name lr-solr-prueba -p 127.0.0.1::8983 lr-solr-prueba:local
   docker port lr-solr-prueba 8983
   ```

3. Usar en `frontend.solr.url` la dirección local del core. En la configuración global del worker `frontendIndexer` de la **copia**, ajustar también `solrUrl` a esa misma dirección. Este valor persistido en `application_worker_configuration.configuration` prevalece sobre el valor de Spring. El navegador comprueba el destino efectivo antes de admitir la acción.
4. Con Chrome y Playwright para Python instalados, ejecutar el siguiente comando. La contraseña se solicita en la terminal o se lee de `ADMIN_TEST_PASSWORD`.

   ```sh
   python3 testing/admin-ui/verificar_indexacion.py \
     --origen "http://127.0.0.1:${PUERTO_ADMIN}" --usuario "${USUARIO_ADMIN_PRUEBA}" \
     --solr "http://127.0.0.1:${PUERTO_SOLR}/solr/biblio" --almacen "${COPIA_DATA}"
   ```

5. Para repetir desde cero, preparar otro índice desechable vacío y actualizar el destino en la copia. El script rechaza un índice PA que ya contenga documentos. Escribe el comando mediante la interfaz y lee las evidencias a través de la API, SQLite y Solr. Para comprobar persistencia, reiniciar ese contenedor, consultar su puerto con `docker port` y repetir la consulta por red.
