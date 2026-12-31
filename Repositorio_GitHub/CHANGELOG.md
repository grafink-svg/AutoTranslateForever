# 1.3.6 (Beta) — 31/12/2026
- Excluye completamente los canales de hermandad y oficiales del procesamiento automático del addon: sin etiquetas nuevas, cola, diccionario, memoria ni solicitudes a Windows. Los mensajes de estos canales se envían y reciben en su idioma original.
- Los enlaces antiguos de hermandad no vuelven a activar traducciones. Los comandos explícitos /g y /o en la ventana del addon conservan el texto original.
- Se mantienen grupo, banda, susurros, ajustes, protocolo de retorno de 1.3.5 y Windows 1.3.5 (sin cambios). No es necesario reinstalar Windows si ya tienes esa versión.
- Pruebas simuladas Lua: ráfagas de hermandad, mensajes salientes, enlace antiguo, grupo y banda, combate y permisos. Pendiente prueba real de esta corrección en WoW Forever.

# 1.3.5 — 31/12/2026
- Nuevo protocolo de dos fases para la recepción en línea: preparar la traducción en Windows (sin foco), y solicitar el retorno automático al chat solo cuando el personaje está quieto, fuera de combate y sin otro cuadro de escritura activo. No se repite la consulta al proveedor para devolver el resultado ya preparado.
- La autorización de devolución dura hasta 0,55 s; el puente comprueba que sigue visible inmediatamente antes de usar el teclado. Si se mueve el personaje, empieza combate o se pierde foco, se retira la autorización. No hay devolución automática por teclado en movimiento/combate. Una pulsación coincidente con la breve ventana aún podría perderse.
- Los resultados en línea también se muestran en la ventana Windows; caché y diccionario permanecen en el chat. La cola de retornos es acotada (40, máximo 75 s y tres intentos). Los mensajes privados siguen sujetos al permiso específico.
- Se conserva el retorno manual [ES], traducción de grupo, banda, hermandad y susurros, destinatarios salientes, inicio automático y ajustes. Se requiere instalar ambos ZIP 1.3.5; Windows mantiene el motor original y los recursos visuales y añade la capa Retorno_seguro.py al arranque.
- Diagnóstico: los contadores Windows indican preparaciones publicadas, Enviados indica intentos de retorno y Devueltos resultados recibidos (incluidos los clics manuales). Se han comprobado la codificación de los paquetes y escenarios de movimiento, combate, foco, retorno, caducidad y privacidad mediante simulación Lua y pruebas Python con un puente Windows simulado. El mantenedor ha probado la versión en su instalación de WoW Forever y Windows: durante el combate, la devolución de mensajes puede aplazarse y después reanudarse; no observó problemas de movimiento ni de habilidades durante las pruebas realizadas. Esto no garantiza el comportamiento en todas las situaciones.

# 1.3.4 (Beta) — 31/12/2026
- Corrige la inmovilización al recibir mensajes: la recepción automática ya no abre ni enfoca el receptor de teclado invisible, ni solicita a Windows que escriba de vuelta. El texto se traduce con memoria/diccionario dentro del juego o, si necesita Internet, automáticamente en la ventana de Windows. Pulsa [ES] para solicitar el retorno manual al chat fuera de combate.
- Se incluyen grupo, líderes, banda, avisos, hermandad y susurros entrantes; se evitan duplicados entre pestañas, mensajes propios y ecos salientes. Cola automática acotada; sin reproducción de peticiones al terminar el combate.
- Los susurros en línea automáticos requieren permiso separado (por privacidad): Ajustes > Susurros automáticos en línea, o /tf susurros on. Sin él se usa el diccionario local; el clic manual sigue disponible si se autoriza el servicio.
- Envío de susurros: conserva /w Nombre o /cw Nombre Apellido según el destinatario. Bloquea el envío si un susurro pendiente llega a otra conversación. En combate, traducción local o portapapeles para pegar en el susurro correcto.
- No se reintenta automáticamente un envío pendiente ni se reabre el cuadro de chat por un tiempo de espera. Si no se confirma un envío, /tf recuperar restaura voluntariamente el borrador con su canal/destinatario. La traducción al escribir y las preferencias existentes se conservan.
- El ejecutable de Windows 1.3.2 y el paquete Windows 1.3.3 permanecen sin cambios, incluido el arranque automático opcional.
- Pruebas simuladas Lua satisfactorias: ausencia de foco y paquetes de teclado en recepción automática, combate, foco de escritura, memoria, deduplicación, autorización, retorno manual, ráfagas, destinatario y recuperación. Pendiente verificar 1.3.4 en Windows y WoW Forever reales antes de publicar.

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
