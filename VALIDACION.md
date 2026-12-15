# Validación de Codex Legacy Desktop v0.1.0

## Entorno verificado

- macOS 11.7.11, Intel x86_64
- Apple Command Line Tools 12.5.1
- Swift 5.4.2 con SDK macOS 11.3
- Python 3.8.2
- Codex CLI 0.177.4

## Resultados

| Comprobación | Resultado |
|---|---|
| Pruebas del puente MCP (`python3 -m unittest discover -s Tests -v`) | 7/7 pasaron desde Terminal normal |
| Compilación `Scripts/build.sh` | Correcta; ejecutable Mach-O x86_64, deployment target macOS 11.0 |
| Firma local del bundle | `codesign --verify --strict` pasó; firma ad hoc, no notarizada |
| Instalación en `~/Applications` | Correcta |
| MCP `mac_legacy` | Registrado y habilitado en Codex |
| Estado, lista de apps e inspección de accesibilidad | Respondieron correctamente |
| Captura MCP | Llegó como imagen JPEG real de 1600×1000 |
| Control básico | Se abrió Calculadora; clic en `2` y tecla `3` mostraron `23`; se limpió el cálculo |

## Límites de esta validación

- Se probó macOS 11.7.11; no se probó cada versión menor de Big Sur ni otros Mac Intel.
- La conversación interna de la app contra todas las variantes de Codex `app-server` no se verificó de extremo a extremo.
- El DMG no se generó ni notarizó.
- Los permisos de Grabación de pantalla y Accesibilidad fueron concedidos manualmente por el usuario.

Las pruebas del puente validan el protocolo, validación de argumentos, fallos cerrados y el transporte simulado de una imagen. La captura real y el control básico se comprobaron separadamente a través del MCP instalado en esta Mac.
