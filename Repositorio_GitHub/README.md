# AutoTranslate Forever

Traductor inglés-español para WoW Forever Classic Plus con interfaz en español.

**Addon 1.3.6 (Beta) · Windows 1.3.5** · Cliente objetivo: 1.60.1.71346 (interfaz 16001).
Mantenido por **grafink-svg** (GitHub) / **o0_loko_0o** (CurseForge).

Esta edición independiente está basada en [TranslateForever, de PlusWorks Studio](https://github.com/aktalaybilisim/TranslateForever), bajo licencia MIT. No está afiliada a PlusWorks Studio ni a Blizzard. Se conservan sus créditos y licencia.

## Descarga e instalación

Descarga el addon 1.3.6 y, si aún no lo tienes, Windows 1.3.5 en [Releases](https://github.com/grafink-svg/AutoTranslateForever/releases).
El programa de Windows se descarga manualmente. No está incluido en el addon. **Si ya tienes Windows 1.3.5, solo actualiza el addon.**

1. Cierra WoW. Si tienes la versión anterior en una carpeta llamada TranslateForever, guárdala fuera de Interface/AddOns.
2. Extrae el ZIP del addon en Interface/AddOns. Debe quedar `Interface/AddOns/AutoTranslateForever/AutoTranslateForever.toc`.
3. Extrae el ZIP completo para Windows en una carpeta aparte, conservando `_internal` y `Art`. Abre AutoTranslateForever.exe o activa una vez `Inicio_automatico.vbs` para que se abra al detectar WoW. Consulta [instalación (ES)](INSTALL_ES.md) / [installation (EN)](INSTALL_EN.md).
4. Abre WoW. El primer inicio muestra un aviso de privacidad. Autoriza la traducción en línea si estás de acuerdo, o elige Solo local.
5. Escribe `/tf test` fuera de combate y comprueba la conexión. Usa `/tf` para abrir los ajustes.

En instalaciones nuevas, Enter traduce y Mayús+Enter envía el mensaje original. Puedes cambiarlo en Ajustes. Los ajustes existentes se conservan; guarda una copia de SavedVariables antes de migrar una instalación anterior. Consulta el LEEME de cada ZIP.

## Funciones
- Traducción automática entrante en grupo, banda y susurros (incluidos líderes y avisos). Para autorizar susurros automáticos en línea, usa /tf susurros on.
- Hermandad y oficiales quedan fuera de la traducción del addon; su chat funciona normalmente en el idioma original.
- Etiqueta de idioma del texto original, consultas manuales, mensajes rápidos y rueda.
- Cola de solicitudes, diccionario local, memoria y traducción de misiones.
- Windows en español e inglés con servicio de traducción configurable.
- Diseño personalizado de banderas española y británica.

**Recepción automática en dos fases:** Las traducciones en línea se preparan en Windows sin usar el teclado. El resultado se muestra en su ventana y vuelve automáticamente al chat cuando el personaje permanece quieto, fuera de combate y sin un cuadro de texto abierto. La autorización de retorno dura como máximo 0,55 segundos por intento (hasta tres intentos por mensaje, separados); si se inicia movimiento o combate, se cancela. Puede perderse una pulsación si coincide con esa ventana breve: el retorno usa el portapapeles y el teclado del cliente. Mientras corres o combates, Windows muestra las traducciones en línea y el chat muestra las locales; no se intenta devolver texto al chat en movimiento o combate. El cliente puede ocultar mensajes que no pueden traducirse. Pulsa [ES] para solicitar la devolución manual fuera de combate.

Los mensajes que escribes mantienen la traducción con Enter. Los susurros usan el destinatario original (/w o /cw). En combate, una traducción saliente que no esté en memoria/diccionario se deja en el portapapeles para enviarla manualmente. Si un envío no se confirma, usa /tf recuperar; el addon no vuelve a abrir el chat solo. Consulta las normas de tu servidor respecto a programas externos.

## Estado de las pruebas
La corrección 1.3.6 pasó pruebas simuladas Lua de exclusión de hermandad y oficiales y regresión de grupo, banda y susurros; pendiente prueba real. La versión 1.3.5 pasó pruebas simuladas Lua y Python de preparación, devolución mediante autorización corta, retirada al moverse, permisos y destinatarios. El mantenedor ha probado la versión en su instalación de WoW Forever y Windows: durante el combate, la devolución de mensajes puede aplazarse y después reanudarse; no observó problemas de movimiento ni de habilidades durante las pruebas realizadas. Esto no garantiza el comportamiento en todas las situaciones. El ejecutable de Windows fue reempaquetado conservando el motor y sus bibliotecas; la nueva capa está incluida como código fuente.

La traducción automática de grupo y banda fue probada por el mantenedor en el cliente real. La respuesta puede tardar según la conexión, el proveedor y la cola. Otras combinaciones de clientes, servicios y situaciones de combate no se garantizan. El ejecutable de Windows personalizado no está firmado digitalmente. La recuperación de combate de 1.3.3 pasó pruebas simuladas Lua. El mantenedor confirmó el funcionamiento de la traducción durante el combate y los arranques automáticos del traductor en su instalación real de WoW Forever y Windows, incluso tras cerrarlo manualmente o reiniciar el equipo.

## Código y privacidad
`addon/AutoTranslateForever/`: fuente Lua del addon.
`windows/Personalizacion.py`: capa visual, idiomas y corrección del valor de reserva del diálogo de ajustes. El ejecutable 1.3.2 integra esta capa con el motor compilado original 1.8.2; el repositorio no incluye todo el código fuente del motor. Windows 1.3.5 conserva el motor y añade Retorno_seguro.py a su arranque. Los scripts de inicio opcionales están en `windows/`.
Consulta el [aviso de privacidad](PRIVACIDAD.md) y el [historial](CHANGELOG.md).
