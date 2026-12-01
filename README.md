# Gestor de Licencias · App de escritorio

Aplicación Flutter para **Windows, Linux y macOS** que administra las licencias de nuestros productos a través de la API **GestorLicenciasAPI**.

## Funciones

- **Licencias**:
  - crear, editar, borrar, activar o desactivar y regenerar la clave;
  - caducidad con fecha o sin límite («No caduca»);
  - máximo de equipos, o sin límite;
  - copiar la clave con un clic;
  - buscar por titular, email, notas o por la propia clave;
  - filtrar por producto y por estado (activas, inactivas o caducadas);
  - ver los equipos en los que se ha validado cada licencia y liberarlos.
- **Productos**: crear, editar y borrar. Cada producto tiene su clave pública, lista para copiar e incrustar en el producto.
- **Auditoría**: inicios de sesión, intentos fallidos y todos los cambios.
- **Mi cuenta**: cambiar la contraseña y activar la verificación en dos pasos (código QR para la aplicación de autenticación).

## Seguridad

- Solo admite conexiones **HTTPS** (HTTP solo hacia `localhost`).
- Si el servidor usa un certificado propio, se carga su **certificado raíz** y la app confía **solo** en él. Así nadie puede hacerse pasar por el servidor aunque el equipo tenga otras autoridades instaladas.
- El token de sesión solo se guarda en memoria: no queda en el disco y al cerrar la app hay que volver a entrar. La sesión caduca tras 30 minutos sin uso.

## Primer uso

1. Abre la app y escribe la dirección del servidor, por ejemplo `https://185.230.55.65:9444`.
2. Si el servidor no tiene dominio (certificado propio de Caddy), carga el **certificado raíz**. Se saca en el servidor con:
   ```bash
   docker exec licencias-caddy cat /data/caddy/pki/authorities/local/root.crt > caddy-raiz.crt
   ```
3. Pulsa **Probar conexión** y después **Guardar**.
4. Entra con tu usuario y contraseña. Se recomienda activar la verificación en dos pasos en *Mi cuenta*.

## Instalación

El workflow de GitHub Actions (`.github/workflows/compilar.yml`) genera los paquetes en cada push a `main`. Están en la pestaña *Actions*, dentro de cada ejecución, en el apartado *Artifacts*. Si subes una etiqueta (`git tag v1.0.0 && git push --tags`), también crea una *Release* con ellos.

| Sistema | Paquete | Cómo instalar |
|---|---|---|
| Windows | `…-windows-instalador.exe` o `…-windows-x64.zip` | Ejecuta el instalador o descomprime el ZIP y abre `gestor_licencias.exe` |
| Linux | `…-linux-x64.tar.gz` | Descomprime y ejecuta `GestorLicencias/gestor_licencias`. Necesita GTK 3, que ya viene en Ubuntu, Debian o Fedora con escritorio |
| macOS | `…-macos.zip` | Descomprime y arrastra *Gestor de Licencias* a Aplicaciones. Como no está firmada, la primera vez hay que abrirla con clic derecho → *Abrir* |

> Para que Windows y macOS no muestren avisos al instalarla hay que firmar la app: con un certificado de firma de código en Windows y con una cuenta de Apple Developer, firma y notarización en macOS.

## Desarrollo

Hace falta Flutter estable (3.44 o posterior).

```bash
flutter pub get
flutter run -d linux        # o windows / macos
flutter analyze && flutter test
flutter build linux --release   # Windows y macOS se compilan en su propio sistema
```

Sin Flutter instalado, se puede compilar Linux con Docker:
```bash
docker run --rm -v "$PWD":/app -w /app ghcr.io/cirruslabs/flutter:stable sh -c \
  "apt-get update && apt-get install -y clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev && flutter build linux --release"
```

### Estructura
```
lib/
  api/cliente_api.dart     Cliente HTTP (HTTPS y certificado raíz fijado)
  api/modelos.dart         Licencia, Producto, Equipo…
  estado/sesion.dart       Configuración del servidor y sesión
  pantallas/               Login, licencias, productos, auditoría y cuenta
  util/comun.dart          Formatos de fecha, diálogos y componentes comunes
instalador/windows.iss     Instalador de Windows (Inno Setup)
```
