# Tratamiento de datos
El addon trabaja localmente por defecto. La traducción externa requiere una
autorización explícita: Ajustes > Autorizar envío de textos al traductor en línea.
Para dejar de enviar nuevos textos, desmarca la opción o usa `/tf privacidad off`.
Las solicitudes ya entregadas al programa o al proveedor pueden terminar.

## Qué se procesa
- Chat del grupo y banda, incluyendo mensajes del líder y avisos de banda.
- Mensajes que el usuario solicita traducir, incluidas traducciones salientes
  y textos de misiones. El autor/canal puede aparecer en el puente y sus
  mensajes locales. No se debe compartir información privada sin permiso.
- En modo local, el addon puede conservar memoria de traducciones, mensajes
  rápidos y diccionario en las SavedVariables de WoW.
- El programa de Windows recibe textos leyendo la cuadrícula de píxeles
  mostrada por el addon; envía el contenido al proveedor de traducción elegido.
  Usa Google Translate por defecto. Otros servicios configurables pueden
  recibir el texto y Google se puede usar como respaldo ante un fallo.
- El programa tiene funciones de portapapeles y envío de teclado para entregar
  traducciones, un atajo de texto seleccionado fuera del juego y una opción
  manual de guardar una captura de diagnóstico. Los registros y la
  configuración del motor se almacenan localmente.
- Los textos introducidos manualmente en la aplicación pueden traducirse
  con el servicio seleccionado aunque el addon esté en modo local.

Revisa los términos y las políticas de los proveedores elegidos. No se
puede garantizar qué conservan esos terceros. Evita introducir datos sensibles
o privados y no compartas los registros, claves API ni capturas sin revisarlos.
Puedes cerrar completamente el programa para detener su funcionamiento.
No se ha añadido telemetría ni un servicio propio de recogida de datos.

## Licencia y seguridad
Motor original de PlusWorks Studio (MIT); edición independiente.
El ejecutable no está firmado digitalmente. Utiliza siempre el ZIP completo
del proyecto y comprueba su integridad. No desactives tu antivirus.

En 1.3.2, el primer inicio solicita esta autorización mediante un diálogo.
Una decisión de aceptar o permanecer en modo local se conserva. Si no se
autoriza, la prueba de conexión únicamente envía una señal diagnóstica sin
texto. Se conservan las preferencias anteriores.

En 1.3.3, el monitor de inicio automático es voluntario. Solo consulta los
nombres y propietario de procesos locales mediante WMI y ejecuta el traductor
ya incluido si detecta WoW. No lee chats, no captura pantalla, no introduce
teclas y no usa la red. Puedes desactivarlo con Desactivar_inicio_automatico.vbs.
El addon conserva temporalmente hasta 40 mensajes legibles en memoria durante
combate (hasta 10 minutos); un mensaje enviado a Windows durante combate
puede volver a consultarse para recuperar su traducción en el chat al salir.
El permiso en línea sigue siendo imprescindible.
