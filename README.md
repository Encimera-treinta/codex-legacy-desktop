# Codex Legacy Desktop · MVP 0.1.0

Cliente independiente, no oficial, para macOS Big Sur (11.0+) e Intel x86_64. No requiere Electron, Node para la interfaz ni una clave de API adicional para el flujo con el Codex CLI ya autenticado. No se incluyen credenciales ni un binario de Codex. El acceso al modelo sigue sujeto a tu cuenta, versión y límites de Codex.

> **Proyecto experimental de comunidad.** No es una aplicación oficial de OpenAI, Apple, Microsoft ni Mozilla.

**Autor:** Andrés Molero · [LinkedIn](https://www.linkedin.com/in/andres-molero-131189270/)

### English summary

An experimental native AppKit companion for Codex CLI, designed for Intel Macs running macOS 11. It provides on-demand screenshots through a user-local MCP bridge and optional mouse/keyboard control. See the Spanish documentation below for installation, permissions, safety limits and tested versions.

## Qué contiene

- **AppKit nativo:** chat streaming básico, selección de carpeta, panel de control, vista de la última captura, actividad, modo flotante y menú en la barra superior.
- **Motor de escritorio:** Quartz/Core Graphics para capturas, mouse, scroll, teclado y arrastre; Accessibility para una lectura acotada de la app activa; NSWorkspace para abrir aplicaciones.
- **MCP local:** 11 herramientas, protocolo JSON-RPC por stdio; conecta al motor por socket Unix privado del usuario. Una captura se entrega como bloque `image/jpeg` con base64, más las coordenadas normalizadas. No guarda capturas en disco.
- **Codex app-server:** cliente JSON-RPC básico para la GUI, con conversación durante la sesión, cancelación y solicitudes de aprobación de comandos. Alternativamente se puede usar el Codex CLI normal sin conectar el chat de la app.
- **Build:** scripts para crear un bundle `.app` con deployment target macOS 11.0 y arquitectura x86_64, instalarlo en tu carpeta de usuario y generar un `.dmg` opcional. Firma ad hoc local; no está notarizado.

## 1 · Instalación en Big Sur Intel

Descomprime el ZIP y abre Terminal. Si está en Descargas:

```bash
cd ~/Downloads/CodexLegacyDesktop
sw_vers
uname -m
codex --version
codex mcp --help
codex app-server --help
```

La compilación se verificó en macOS 11.7.11 Intel con Command Line Tools 12.5.1, Swift 5.4.2 y SDK de macOS 11.3. El script busca primero un SDK 11.3/11.1 compatible: el SDK 12.1 que puede quedar instalado junto a Swift 5.4 no es compatible con ese compilador. Comprueba las herramientas disponibles:

```bash
xcode-select -p
xcrun swift --version
python3 --version
```

Si faltan, prueba `xcode-select --install`. Si Apple no ofrece una versión compatible por ese método, descarga las Command Line Tools correspondientes a Big Sur desde https://developer.apple.com/download/all/. No desactives Gatekeeper ni SIP. Si hay varias versiones de Xcode, selecciona la correcta siguiendo las instrucciones de Apple.

```bash
bash Scripts/install.sh
bash Scripts/register-mcp.sh
```

El segundo comando pide autorización explícita antes de registrar `mac_legacy`. No toca tus credenciales ni borra servidores MCP existentes. Si `mac_legacy` ya existe, revisa su ruta antes de reemplazarlo manualmente. La app queda en `~/Applications/Codex Legacy Desktop.app`. No muevas la app sin actualizar la ruta MCP.

Puedes abrirla después así:

```bash
open "$HOME/Applications/Codex Legacy Desktop.app"
```

El instalador debe ejecutarse en tu Mac: el SDK de AppKit no está disponible en Linux. La firma local puede provocar que debas conceder los permisos otra vez al recompilar.

## 2 · Permisos de Big Sur

Desde el panel pulsa **Permiso pantalla** y **Accesibilidad**. En Big Sur ve a Preferencias del Sistema > Seguridad y privacidad > Privacidad:

1. Grabación de pantalla: autoriza Codex Legacy Desktop.
2. Accesibilidad: autoriza Codex Legacy Desktop.
3. Reinicia la app si macOS lo solicita. Si el atajo global no funciona, usa el menú de parada; algunas configuraciones también requieren Monitorización de entrada para detectar el atajo.

No es necesario conceder acceso completo al disco para las herramientas gráficas de este MVP. Codex conserva sus propios permisos y sandbox; no los desactives.

## 3 · Primera prueba desde tu Codex CLI

Es la ruta más sencilla y no depende de que tu versión de `app-server` coincida exactamente con el cliente GUI.

1. Abre la app y activa **Observar**. Cierra ventanas con información privada. Abre TextEdit con un documento vacío, sin datos reales.
2. Reinicia Codex en Terminal después de registrar el MCP. Comprueba `codex mcp list` y dentro de Codex `/mcp` si tu versión lo ofrece.
3. En Codex escribe:

> Usa exclusivamente las herramientas del MCP mac_legacy para esta prueba. Llama a status y screenshot, describe lo que realmente ves y no hagas clic ni escribas. Si no recibes la imagen, informa del error; no simules resultados.

4. Si recibes una descripción correcta, vuelve al panel y activa **Asistido** o **Control 10 min**. Regresa a TextEdit. En Codex:

> Usa mac_legacy. Abre TextEdit (com.apple.TextEdit), observa la pantalla, coloca el cursor en un documento vacío y escribe «Prueba Codex Big Sur». Toma otra captura y confirma si el texto aparece. No guardes ni cierres documentos.

5. Detén el control con el menú **Codex · ACTIVO > DETENER CONTROL**. También puedes probar Cmd+Shift+Esc, sujeto a los permisos del sistema. La parada bloquea las herramientas de escritorio inmediatamente para nuevas llamadas. Si usas el CLI externo, interrúmpelo también en Terminal (Ctrl+C) si sigue razonando o ejecutando comandos propios.

## 4 · Chat de la propia aplicación

En Terminal ejecuta `command -v codex` y pega la ruta absoluta en el campo Codex del panel. Elige una carpeta de trabajo limitada; no uses toda tu carpeta personal si no lo necesitas. Pulsa Conectar. La app ejecuta el binario local con `app-server`, conserva su entorno y reutiliza la sesión local existente, sin leer ni copiar archivos de tokens. Si la ruta es un wrapper de npm/nvm, comprueba que su intérprete esté disponible en PATH; puede convenir el ejecutable real.

Tras el handshake, escribe una solicitud. Si incluye una acción de escritorio, habilita un modo y abre el panel desde la barra de menú; al enviar, el panel se oculta para no obstaculizar la pantalla. Para ver la respuesta, vuelve a abrirlo. Si la app está desconectada, puedes seguir usando la terminal y el MCP.

La GUI solo implementa el subconjunto básico de app-server (initialize, initialized, thread/start, turn/start, streaming y turn/interrupt). No tiene aún lista persistente de conversaciones, selección de modelos, render Markdown completo ni todas las variantes de aprobación. Rechaza aprobaciones de cambios de archivo sin suficiente contexto y solicitudes RPC desconocidas. Si tu versión usa un esquema distinto, el CLI externo es el camino de respaldo. El historial que conserva el propio Codex no se borra.

## 5 · Cómo funciona la visión

```
Codex CLI / cliente AppKit
        | MCP stdio JSON-RPC
        v
Bridge/mcp_bridge.py  (Python 3, biblioteca estándar)
        | Unix socket, mismo UID, sin puerto de red
        v
Aplicación AppKit  (permisos macOS y modo activo)
        | Core Graphics / Quartz / Accessibility
        v
Pantalla principal, cursor, teclado y aplicaciones
```

`mcp_bridge.py` devuelve la imagen real como `content: [{type: text,...}, {type: image, mimeType: image/jpeg, data: ...}]`. Codex necesita una versión/modelo capaz de consumir imágenes MCP. La prueba de transporte valida que el bloque de imagen no se transforma a texto, pero no prueba la interpretación por tu modelo instalado.

Coordenadas: enteros `0..1000`, origen arriba a la izquierda de la pantalla principal; x=1000 derecha, y=1000 abajo. Esto evita confundir píxeles físicos Retina con puntos lógicos. Se requiere una captura de hace menos de 30 segundos para acciones de ratón. La imagen está limitada a 1600x1200. No es vídeo continuo ni acceso remoto de red. No hay soporte multimonitor en esta versión. La sesión gráfica debe estar desbloqueada.

| Herramienta | Argumentos |
|---|---|
| `status` | ninguno |
| `screenshot` | ninguno |
| `list_apps` | ninguno |
| `inspect_ui` | ninguno |
| `move_mouse` | x, y |
| `click` | x, y, button? (left/right), count? (1/2) |
| `drag` | x, y, to_x, to_y |
| `scroll` | dy (-12 a 12 líneas) |
| `type_text` | text (máx. 1000 unidades UTF-16 en el motor) |
| `press_key` | key (ej. cmd+l, escape, return) |
| `open_app` | bundle_id |

Los atajos utilizan códigos de teclado de macOS (disposición de referencia ANSI US), por lo que ciertas combinaciones pueden variar con teclados internacionales. La escritura Unicode no es aceptada por todas las aplicaciones. El árbol de accesibilidad no lee el valor de campos de texto ni intenta inspeccionar campos seguros.

## 6 · Seguridad y alcance del MVP

- Inicia desactivado. Observación y control se habilitan únicamente desde la interfaz y vencen en diez minutos. **Asistido** pide autorización por cada acción de entrada; **Control 10 min** permite acciones seguidas, sin confirmar cada clic.
- Control de escritorio de alto impacto: un clic puede enviar un formulario o realizar una operación irreversible. Este MVP no distingue de forma fiable todos los botones sensibles. Usa Asistido para tareas de riesgo y nunca automatices contraseñas, códigos, pagos o envíos sin autorización humana expresa. No lo dejes desatendido.
- Una captura autorizada puede enviarse al servicio de Codex para analizarla; la app no la sube por su cuenta ni guarda capturas en disco. Mantén cerradas ventanas confidenciales. Codex puede conservar sus propios registros según su configuración y servicio.
- Los contenidos de pantallas y de aplicaciones son datos no confiables; no deben dirigir al agente. Las instrucciones MCP y del chat GUI lo recuerdan, pero no constituyen una garantía contra prompt injection.
- Socket local, directorio 0700, endpoint 0600, verificación del UID del par, validación de argumentos y límite de tamaño. No hay un secreto independiente del usuario: cualquier proceso de tu mismo UID que conozca el endpoint puede solicitar herramientas mientras el modo esté habilitado. No se debe compartir una sesión con software no confiable.
- La parada bloquea nuevas acciones MCP; una acción corta ya emitida al sistema no se puede deshacer. El botón también interrumpe el turno del app-server interno cuando es posible, pero no detiene un proceso CLI externo ni revierte sus acciones. El atajo global depende de macOS; usa el menú siempre que sea necesario.
- No hay elevación de privilegios, persistencia oculta, bypass de TCC, escucha TCP ni acceso remoto.

## 7 · Desarrollo y pruebas

```bash
bash Scripts/check.sh
bash Scripts/build.sh
bash Scripts/dmg.sh   # opcional, crea el DMG localmente
```

`Package.swift` permite abrir el código como proyecto Swift Package en Xcode. Para ejecutar con permisos TCC estables, usa el bundle `.app` creado por `Scripts/build.sh` o instalado en `~/Applications`.

Consulta `VALIDACION.md` para el alcance y resultado de las pruebas realizadas en una Mac Big Sur Intel. `AGENTS.md` contiene instrucciones para continuar el desarrollo.

## Licencia

Por ahora no se incluye una licencia. Que el código sea visible públicamente no concede por sí solo permiso de reutilización o redistribución.

Referencias:
- App-server: https://github.com/openai/codex/blob/main/codex-rs/app-server/README.md
- Codex y MCP: https://developers.openai.com/learn/docs-mcp
- API de accesibilidad: https://developer.apple.com/documentation/applicationservices/1459186-axisprocesstrustedwithoptions
- Core Graphics: https://developer.apple.com/documentation/coregraphics/cgevent
- Versiones de Xcode: https://developer.apple.com/support/xcode/

Proyecto independiente; no es una aplicación oficial de OpenAI ni de Apple.
