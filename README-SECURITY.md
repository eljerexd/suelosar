# Seguridad local

## Firma Android

1. Guardá el keystore `.jks` o `.keystore` dentro de `keys/`.
2. Si `android/key.properties` todavía no existe, copiá la plantilla:
   `Copy-Item .\key.properties.example .\android\key.properties`.
   Si ya existe, no la sobrescribas; completá sus valores localmente.
3. En `android/key.properties`, completá alias y contraseñas sin copiarlos a
   Gradle ni a archivos versionados. `storeFile` puede apuntar a
   `keys/NOMBRE_DEL_KEYSTORE.jks` desde la raíz del repositorio.
4. Conservá dos copias de respaldo cifradas del keystore en ubicaciones o
   medios separados. Verificá que ambas puedan recuperarse y no las guardes
   sin cifrar en Git ni en almacenamiento compartido.

## Configuración local

`secrets.properties.example` es solo una plantilla. No pongas claves de
servicio, secretos de servidor ni credenciales administrativas en una app
Android; los valores incluidos en un paquete cliente pueden extraerse.

Los archivos locales `key.properties`, `secrets.properties`, `.env` y los
keystores están excluidos de Git. Revisá `git status` antes de publicar cambios.
