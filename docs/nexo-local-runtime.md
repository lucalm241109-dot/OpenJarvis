# NEXO Engine: instalación local y conexiones

NEXO tiene dos partes. La web de Vercel contiene la interfaz; el motor de IA, la memoria y la voz deben ejecutarse en tu propio ordenador. Vercel no puede arrancar Ollama ni acceder al disco o al micrófono de tu PC.

## 1. Preparar el motor en Windows

Hazlo en un ordenador personal en el que tengas permiso para instalar programas. No ejecutes el instalador en un equipo del instituto o administrado por otra persona sin autorización.

1. Instala Git si todavía no lo tienes.
2. Abre PowerShell y clona **tu fork**, no el repositorio original:

   `git clone https://github.com/lucalm241109-dot/OpenJarvis.git`

3. Entra en la carpeta:

   `cd OpenJarvis`

4. Ejecuta el instalador:

   `./scripts/nexo/setup-windows.ps1`

El script solicita confirmación antes de instalar Ollama, eSpeak NG y las dependencias del motor. Usa detección de hardware de OpenJarvis para elegir un modelo local; después descarga el modelo y configura el servicio para escuchar únicamente en `127.0.0.1:8000`.

El perfil de NEXO activa memoria local SQLite y extracción de recuerdos en el propio PC, búsqueda local de correos y eventos sincronizados mediante herramientas de solo lectura, reconocimiento de voz en español con Faster-Whisper y voz española Kokoro (`ef_dora`). Si ya tenías una configuración, el instalador ofrece volver a detectar el hardware y elegir un modelo Ollama recomendado; primero guarda una copia de seguridad. La primera descarga de Whisper/Kokoro puede producirse al utilizar la voz por primera vez. Después, entra en **Ajustes → Voz** y activa **Reconocimiento de voz** y **Lectura en voz alta**. La lectura automática queda apagada hasta que decidas activarla.

## 2. Conectar la web con el motor

Al terminar, la ventana de PowerShell muestra una **clave API local**.

1. Abre [NEXO](https://nexo-2-0-rho.vercel.app).
2. Entra en **Ajustes → Conexión**.
3. Deja **Dirección API** vacía. La web de producción usará `http://localhost:8000` solo después de que tú pulses el botón de conexión.
4. Pega la clave en **Clave local**. Se guarda en el almacenamiento de este navegador; no la añadas a GitHub ni la envíes por chat.
5. Vuelve a Inicio y pulsa **Conectar motor local**.
6. Chrome puede mostrar una solicitud de permiso para acceder a la red local o a `localhost`. Concédelo solo a la web oficial de NEXO. La primera conexión se inicia al pulsar el botón, no al abrir la página.

La web se sirve mediante HTTPS y declara que el destino es loopback. Los navegadores compatibles pueden exigir ese permiso explícito para que una página pública contacte con un servicio de tu ordenador. <https://developer.chrome.com/docs/modern-web-guidance/guides/security/local-network-access>

Mantén abierta la ventana de PowerShell donde se ejecuta `jarvis serve`. Para detener el motor, pulsa Ctrl+C. Para volver a iniciarlo en otro momento, ejecuta `./scripts/nexo/start-windows.ps1`. No necesitas repetir la instalación.

## 3. Memoria y permisos de las herramientas

El perfil local activa el almacén SQLite y la memoria persistente local. Los recuerdos se quedan en la carpeta `%USERPROFILE%\.openjarvis`; no se suben a Vercel.

Por seguridad, el perfil limita las herramientas iniciales a razonamiento, calculadora y búsqueda web. No activa ejecución de comandos de terminal ni acceso general al sistema de archivos. La confirmación de herramientas queda activada.

## 4. Conectar Gmail y Google Calendar

La integración ya está en el código de OpenJarvis y el motor queda preparado para consultar los datos que sincronices, pero requiere una aplicación OAuth propia y que tú autorices tu cuenta de Google. El instalador no puede aceptar el consentimiento por ti.

1. Crea un proyecto en Google Cloud con ayuda de un adulto responsable si tu cuenta o las políticas de Google lo requieren.
2. Habilita **Gmail API** y **Google Calendar API**.
3. Crea credenciales OAuth para una aplicación de escritorio en ese proyecto.
4. En NEXO, entra en **Conexiones**. En la tarjeta Gmail abre **Conectar con Google (recomendado, solo lectura)**; en Google Calendar abre su tarjeta y pega el mismo ID y secreto de cliente.
5. El navegador abrirá el consentimiento de Google. Revisa los permisos y acepta solo si reconoces la aplicación y estás de acuerdo.
6. No introduzcas tu contraseña normal de Gmail. El ID y el secreto de cliente se envían al motor local y se guardan en la carpeta privada de OpenJarvis; no los subas a GitHub ni los pongas en Vercel.

He dejado los permisos de Google en **solo lectura** por defecto: NEXO puede consultar e indexar correo y eventos, pero no enviar, borrar, archivar correos ni modificar calendarios. Para habilitar acciones de escritura habría que diseñar un permiso separado y mantener confirmación explícita antes de cada acción. Si ya autorizaste una versión anterior con permisos más amplios, revoca el acceso antiguo en tu cuenta de Google y vuelve a autorizarlo para aplicar los nuevos alcances.

## 5. iPhone y automatizaciones

La web instalada en iPhone no puede controlar otras aplicaciones ni el sistema iOS como si tuviera acceso total al dispositivo. iOS exige una aplicación nativa o Atajos, permisos propios y autorizaciones por acción. Esta versión no intenta saltarse esas restricciones ni habilita control invisible del móvil.

Las automatizaciones que puedan enviar mensajes, cambiar calendarios o modificar datos deben conservar una confirmación antes de ejecutarse. En esta configuración, los conectores de Google se quedan en lectura.

## Solución de problemas

- **NEXO indica que no encuentra el motor:** confirma que la ventana de PowerShell sigue abierta y que `http://localhost:8000/health` responde en el mismo PC.
- **401 / clave no válida:** copia de nuevo la clave local que muestra el instalador y comprueba que la dirección API está vacía.
- **Error CORS:** vuelve a ejecutar `scripts/nexo/setup-windows.ps1` desde la carpeta de tu fork para actualizar las direcciones permitidas.
- **No aparece el permiso de red local:** revisa los permisos del sitio de NEXO en Chrome y comprueba que el servicio escucha en `localhost:8000`.
- **La voz no arranca:** comprueba que Faster-Whisper y Kokoro se instalaron y que eSpeak NG está disponible en Windows.
