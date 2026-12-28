# AutoTranslate Forever

Traductor inglés-español para WoW Forever Classic Plus con interfaz en español.

**Versión 1.3.3 (beta)** · Cliente objetivo: 1.60.1.71346 (interfaz 16001).
Mantenido por **grafink-svg** (GitHub) / **o0_loko_0o** (CurseForge).

Esta edición independiente está basada en [TranslateForever, de PlusWorks Studio](https://github.com/aktalaybilisim/TranslateForever), bajo licencia MIT. No está afiliada a PlusWorks Studio ni a Blizzard. Se conservan sus créditos y licencia.

## Descarga e instalación

Descarga ambos ZIP en [Releases](https://github.com/grafink-svg/AutoTranslateForever/releases).
El programa de Windows se descarga manualmente. No está incluido en el addon.

1. Cierra WoW. Si tienes la versión anterior en una carpeta llamada TranslateForever, guárdala fuera de Interface/AddOns.
2. Extrae el ZIP del addon en Interface/AddOns. Debe quedar `Interface/AddOns/AutoTranslateForever/AutoTranslateForever.toc`.
3. Extrae el ZIP completo para Windows en una carpeta aparte, conservando `_internal` y `Art`. Abre AutoTranslateForever.exe o activa una vez `Inicio_automatico.vbs` para que se abra al detectar WoW. Consulta [instalación (ES)](INSTALL_ES.md) / [installation (EN)](INSTALL_EN.md).
4. Abre WoW. El primer inicio muestra un aviso de privacidad. Autoriza la traducción en línea si estás de acuerdo, o elige Solo local.
5. Escribe `/tf test` fuera de combate y comprueba la conexión. Usa `/tf` para abrir los ajustes.

En instalaciones nuevas, Enter traduce y Mayús+Enter envía el mensaje original. Puedes cambiarlo en Ajustes. Los ajustes existentes se conservan; guarda una copia de SavedVariables antes de migrar una instalación anterior. Consulta el LEEME de cada ZIP.

## Funciones
- Traducción automática entrante en grupo y banda (incluidos líderes y avisos).
- Etiqueta de idioma del texto original, consultas manuales, mensajes rápidos y rueda.
- Cola de solicitudes, diccionario local, memoria y traducción de misiones.
- Windows en español e inglés con servicio de traducción configurable.
- Diseño personalizado de banderas española y británica.

El cliente de juego puede bloquear la lectura de mensajes y el retorno por teclado durante combate. Si permite leer el texto, el diccionario y la memoria siguen activos; el programa externo puede mostrar la traducción y se intenta recuperar el retorno al chat al salir de combate (hasta 40 mensajes, 10 minutos). Puede repetirse una consulta en línea por mensaje. No se eluden restricciones; comprueba las normas de tu servidor respecto a programas externos y automatización de teclado.

## Estado de las pruebas
La traducción automática de grupo y banda fue probada por el mantenedor en el cliente real. La respuesta puede tardar según la conexión, el proveedor y la cola. Otras combinaciones de clientes, servicios y situaciones de combate no se garantizan. El ejecutable de Windows personalizado no está firmado digitalmente. La recuperación de combate de 1.3.3 pasó pruebas simuladas Lua. El mantenedor confirmó el funcionamiento de la traducción durante el combate y los arranques automáticos del traductor en su instalación real de WoW Forever y Windows, incluso tras cerrarlo manualmente o reiniciar el equipo.

## Código y privacidad
`addon/AutoTranslateForever/`: fuente Lua del addon.
`windows/Personalizacion.py`: capa visual, idiomas y corrección del valor de reserva del diálogo de ajustes. El ejecutable 1.3.2 integra esta capa con el motor compilado original 1.8.2; el repositorio no incluye todo el código fuente del motor. Windows 1.3.3 reutiliza ese ejecutable sin cambios. Los scripts de inicio opcionales están en `windows/`.
Consulta el [aviso de privacidad](PRIVACIDAD.md) y el [historial](CHANGELOG.md).
