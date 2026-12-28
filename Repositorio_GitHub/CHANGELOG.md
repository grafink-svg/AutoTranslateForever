# 1.3.3 (Beta) — 28/12/2026
- Si comienza el combate durante una petición, libera el receptor y cancela los reintentos de teclado sin confundir el combate con una desconexión del puente.
- Mantiene las traducciones locales de los textos que el cliente permite leer. Traducción en Windows como alternativa durante el combate y recuperación automática al salir (40 mensajes, 10 minutos como máximo). No accede al chat oculto.
- Evita peticiones simultáneas al receptor y ajusta la espera al tamaño de la cola.
- Control de ventana Windows con reintento de mostrar/ocultar y comprobación de reconexión.
- Inicio automático opcional en Windows al detectar WoW, mediante monitor local que evita abrir una segunda instancia detectada y vuelve a abrir el traductor si se cierra durante WoW.
- Se conserva el ejecutable de Windows 1.3.2, los ajustes, la licencia, la autorización explícita y los recursos visuales.
- Pruebas simuladas Lua: interrupción de una petición, recuperación, memoria local, valores ocultos, revocación del permiso y control de ventana. Pruebas reales del mantenedor (WoW Forever y Windows): traducción al escribir durante el combate sin incidencias, arranque automático al iniciar WoW, recuperación del traductor tras cerrarlo manualmente y arranque tras apagar y volver a iniciar el equipo. Resultados satisfactorios en su instalación.

# 1.3.2 (beta)
- Traducción al escribir activada de fábrica en instalaciones nuevas.
- Autorización explícita de traducción en línea mediante aviso del primer inicio.
- Indicador de modo local cuando falta autorización o se elige no conectarse.
- Corrección de Ajustes de Windows: valor de reserva español en lugar de turco.
- Nombres de autor y enlace propio de distribución.
- Prueba del mantenedor: traducción automática de grupo y banda con respuesta recibida.

# 1.3.1
- Cola de traducciones para evitar solicitudes simultáneas y respetar el foco de escritura.
- Traducción mostrada en la pestaña correspondiente.
- Comando /tf diagnostico con contadores por canal sin textos ni nombres.

# 1.3.0
- Carpeta y TOC AutoTranslateForever, retirado identificador CurseForge original.
- Autorización explícita de traducción en línea, modo local inicial y documentación.
- Windows y addon con diseño personalizado, conservación del motor original.
