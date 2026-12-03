# Migración de Zen a Tarn

Estado a 2026-12-03. Objetivo de Alberto: que, al volver, Tarn tenga lo mismo que Zen: sesiones de Google iniciadas, gestor de contraseñas y el aspecto de Caelestia.

## Tarn

- Navegador Rust sobre WebKitGTK 6 (paquete `tarn` 0.1.9, `/usr/bin/tarn`). Datos en `~/.local/share/tarn/` (`tarn.db` SQLite con WAL, `webkit/`, `filters/`, `agent.sock`).
- Ajustes en la tabla `settings` de `tarn.db`. `agent_control|on` está activado. El tema claro/oscuro se guarda en `theme.dark` y `theme.light` (por ejemplo `builtin:graphite`).
- Documentación del proyecto: https://github.com/Quavon-dev/tarn-browser (`docs/themes.md`, `docs/shared-core.md`).

## MCP

- Registrado en la config del proyecto como `/usr/bin/tarn --mcp` (stdio). Las sesiones lo leen al arrancar; en una sesión ya abierta hay que usar `/mcp` o reiniciar con `claude --continue`.
- Verificado a mano por stdio: handshake correcto y 17 herramientas (tabs_list, tab_open, tab_close, navigate, back, forward, reload, snapshot, read_text, screenshot, click, type, select, press_key, scroll, wait_for, upload_file, ask_user). Maneja páginas en pestañas de agente, no la interfaz del navegador. Rechaza escribir en campos de contraseña y pregunta al usuario por cada sitio nuevo.

## Datos de Zen

- Perfil activo: `~/.config/zen/kjgtdq4l.Default (release)` (unos 4,8 GB). El otro perfil está vacío.
- Contiene `places.sqlite` (unos 8080 sitios, 11 marcadores), `cookies.sqlite`, `logins.json`, `containers.json`, `zen-sessions.jsonlz4` (espacios y pestañas fijadas de Zen), `chrome/` (userChrome.css y mods de Sine).
- Extensiones de usuario: Bitwarden, uBlock Origin y SponsorBlock (desactivada).

## Qué importa Tarn

- Historial y marcadores de Firefox, y cookies de Firefox en Linux. Zen es Firefox, así que las sesiones de Google deberían viajar con las cookies.
- No importa contraseñas guardadas. No hay importador de espacios ni pestañas fijadas de Zen.
- Al revisar, `tarn.db` ya tenía 3034 entradas de historial y 7 marcadores: comprobar si es un import parcial antes de repetirlo.
- El importador es de la GUI (Settings › Import). Cerrar Zen o copiar el perfil antes, porque `cookies.sqlite` está en uso.

## Tema sincronizado con Caelestia (parte hecha)

- Un tema de Tarn es un único CSS con `@tarn-theme { name; author; version; scheme }`, variables `--tarn-*` en `:root` y bloques `@tarn-site`.
- `caelestia-cli` renderiza cada fichero de `~/.config/caelestia/templates/` a `~/.local/state/caelestia/theme/` en cada cambio de esquema (sintaxis `{{ primary.hex }}`, sin el `#`; `{{ mode }}`).
- Plantilla: `configs/caelestia/templates/tarn.css`, desplegada por `install.sh`. Salida actual: `~/.local/state/caelestia/theme/tarn.css`.

## Pendiente

1. Instalar ese CSS en Tarn una vez (Settings › Appearance › tema desde fichero) y mirar cómo lo guarda `tarn.db` (tabla `themes`: source, name, scheme, css, sha256…; ajuste `theme.dark`).
2. Hook en el `postHook` de `~/.config/caelestia/cli.json` que actualice el CSS del tema en Tarn al cambiar el esquema (comprobar si Tarn recarga en vivo o hay que reiniciarlo).
3. Importar Firefox/Zen (historial, marcadores, cookies) desde la GUI de Tarn.
4. Convertir espacios y pestañas fijadas de Zen a espacios de Tarn: no hay importador; solo por escritura en `tarn.db`, frágil.
5. Gestor de contraseñas: Bitwarden no está en el catálogo oficial de Tarn y su runtime es un subconjunto de MV3. Plan: extensión propia, repo https://github.com/Alberviz/tarn-vaultwarden (ver su `docs/HANDOFF.md`). Mientras tanto, la bóveda web como pestaña fijada.
6. Hacer Tarn el navegador por defecto cuando todo esté migrado.

## Reglas al automatizar la GUI

- El ratón es compartido con Alberto y otros agentes: avisar antes de usar `ydotool`, y no hacerlo mientras Alberto trabaja en el portátil.
- Sin HDMI no se manda nada a la Tele.
