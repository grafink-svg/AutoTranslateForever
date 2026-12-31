# AutoTranslate Forever — Guía de instalación

[English installation guide](INSTALL_EN.md)

**Addon 1.3.6 (Beta) · Windows 1.3.5** · WoW Forever Classic Plus · Cliente objetivo 1.60.1 (71346), interfaz 16001.

> **IMPORTANTE:** AutoTranslate Forever consta de un addon para WoW y una aplicación complementaria portátil para Windows de 64 bits. La traducción en línea necesita la aplicación de Windows. Puedes activar su inicio automático una sola vez (sección 5). Instalar el addon desde CurseForge no instala ni inicia el programa de Windows.

## 1. Descargar los archivos

En [GitHub Releases](https://github.com/grafink-svg/AutoTranslateForever/releases) encontrarás:

- `AutoTranslate_Forever_Addon_1.3.6.zip`: addon del juego. Si ya lo instalaste desde CurseForge, no necesitas instalarlo otra vez.
- `AutoTranslate_Forever_Windows_1.3.5.zip`: aplicación complementaria para Windows.
- `SHA256SUMS.txt`: sumas de comprobación de los ZIP.

Descarga los archivos únicamente desde las páginas oficiales del proyecto. El ejecutable personalizado no está firmado digitalmente; comprueba el SHA-256 y analiza los archivos con tu protección habitual. No desactives el antivirus. Consulta las normas de tu servidor sobre aplicaciones externas y automatización de teclado antes de utilizarlo.

## 2. Instalar el addon de WoW

1. Cierra completamente World of Warcraft.
2. Si tienes instalado el addon original `TranslateForever`, mueve su carpeta fuera de `Interface\AddOns`. No utilices ambas versiones a la vez.
3. Localiza la carpeta de instalación de WoW Forever y abre `Interface\AddOns`.
4. Extrae allí el ZIP del addon. Si se instaló mediante CurseForge, comprueba que la carpeta ya existe.
5. La estructura correcta es:

```text
WoW Forever/
└── Interface/
    └── AddOns/
        └── AutoTranslateForever/
            ├── AutoTranslateForever.toc
            ├── Core.lua
            └── ...
```

Evita que quede una carpeta `AutoTranslateForever` duplicada dentro de otra. Cuando abras el juego, comprueba que el addon aparezca y esté activado.

## 3. Preparar la aplicación de Windows

1. Cierra cualquier instancia anterior de TranslateForever o AutoTranslate Forever.
2. Pulsa con el botón derecho sobre `AutoTranslate_Forever_Windows_1.3.5.zip` y elige **Extraer todo**.
3. Guarda la carpeta extraída en un lugar permanente, separado de `Interface\AddOns`. Por ejemplo, en Documentos.
4. Conserva todos los archivos y carpetas que contiene. La estructura principal debe quedar así:

```text
AutoTranslateForever/
├── AutoTranslateForever.exe
├── _internal/
├── Art/
├── Inicio_automatico.vbs
├── Desactivar_inicio_automatico.vbs
├── Clientes_WoW.txt
├── Personalizacion.py
├── LEEME.txt
└── LICENSE
```

5. Haz doble clic en el icono de **AutoTranslateForever.exe**. Si Windows oculta las extensiones, aparecerá como **AutoTranslateForever**, con tipo Aplicación.

**No ejecutes el programa desde dentro del ZIP ni copies únicamente el archivo EXE.** Es una aplicación portátil; no necesita un instalador, pero sus archivos auxiliares deben permanecer juntos.

### Crear un acceso directo en el escritorio (recomendado)

Con la aplicación abierta, pulsa con el botón derecho sobre su ventana y busca **Añadir accesos directos al escritorio y al menú Inicio**.

También puedes hacerlo manualmente desde el Explorador de archivos: pulsa con el botón derecho en `AutoTranslateForever.exe` y selecciona **Enviar a > Escritorio (crear acceso directo)**. En Windows 11 puede ser necesario pulsar primero **Mostrar más opciones**.

A partir de ese momento, podrás abrir el traductor haciendo doble clic en el icono del escritorio. Si cambias de ubicación la carpeta del programa, actualiza el acceso directo.

## 4. Configuración inicial

1. Abre AutoTranslate Forever en Windows.
2. Abre WoW Forever y entra con tu personaje.
3. En el primer inicio del addon, lee el aviso de privacidad. Selecciona **Autorizar** si aceptas la traducción en línea, o **Solo local** si prefieres utilizar el diccionario sin enviar textos al puente.
4. Escribe `/tf` en el chat y abre **Ajustes**. Comprueba los idiomas:
   - **Mi idioma:** Español.
   - **Idioma del juego:** Inglés.
5. En los ajustes del programa de Windows, comprueba el servicio elegido. Google Translate no necesita clave API. Otros servicios pueden requerir su propia configuración.
6. Si deseas traducción en línea, comprueba que **Siempre sin conexión** esté desactivado.
7. Fuera de combate, escribe `/tf test` para comprobar la conexión. Mantén despejada la esquina superior izquierda de WoW; la aplicación lee allí las solicitudes del addon.

La prueba de conexión sin autorización en línea solo envía una señal diagnóstica, no texto de chat.

## 5. Inicio automático al abrir WoW (nuevo)

1. Cierra la aplicación antigua. Si tenía la opción **Iniciar con Windows** activada, desactívala para evitar arrancar una copia de otra carpeta.
2. En la carpeta permanente del ZIP Windows 1.3.5, haz doble clic en **Inicio_automatico.vbs** y confirma que deseas activar el inicio.
3. El pequeño monitor se inicia con tu sesión de Windows y comprueba periódicamente si está ejecutándose WoW. Cuando detecta el cliente, abre AutoTranslateForever.exe si no existe otra instancia detectada. Si se cierra durante el juego, intenta abrirlo de nuevo; puede tardar hasta unos segundos.
4. Abre WoW normalmente. El icono Windows del chat muestra/oculta el traductor cuando está ejecutándose. Si acaba de cerrarse, espera a que el monitor lo vuelva a abrir y pulsa el icono.
5. Para desactivar el monitor, ejecuta **Desactivar_inicio_automatico.vbs**; después puedes cerrar el traductor completamente.

El monitor es opcional, solo para el usuario actual, sin permisos de administrador. No captura pantalla, no lee chat, no usa el teclado ni accede a Internet. Requiere Windows Script Host y WMI habilitados. Si no está disponible, utiliza el inicio con Windows del menú de la aplicación o ábrela manualmente. Si el cliente tiene otro nombre de ejecutable, añade su nombre exacto a `Clientes_WoW.txt`, desactiva y vuelve a activar el monitor. Si mueves la carpeta de Windows, vuelve a activar el inicio desde su nueva ubicación.

## 6. Uso básico dentro del juego

- Hermandad y oficiales no se traducen en el addon. Sus mensajes permanecen originales.
- La traducción automática entrante cubre grupo, banda y susurros, incluidos líderes y avisos. Para susurros automáticos en línea, activa también «Susurros automáticos en línea» en Ajustes o escribe /tf susurros on.
- En instalaciones nuevas, **Enter** traduce lo que escribes y **Mayús + Enter** envía el mensaje original. Puedes cambiar este comportamiento en Ajustes; tus preferencias anteriores se conservan.
- Puedes recuperar la ventana de Windows mediante el botón Windows del chat o pulsando con el botón derecho en el icono del minimapa.
- Las traducciones en línea se preparan en Windows sin usar el teclado. El resultado se muestra en su ventana y vuelve automáticamente al chat cuando el personaje permanece quieto, fuera de combate y sin un cuadro de texto abierto. La autorización de retorno dura como máximo 0,55 segundos por intento (hasta tres intentos por mensaje, separados); si se inicia movimiento o combate, se cancela. Puede perderse una pulsación si coincide con esa ventana breve: el retorno usa el portapapeles y el teclado del cliente. Mientras corres o combates, Windows muestra las traducciones en línea y el chat muestra las locales; no se intenta devolver texto al chat en movimiento o combate. El cliente puede ocultar mensajes que no pueden traducirse.

| Comando | Función |
| --- | --- |
| `/tf` | Abrir la ventana principal |
| `/tf ajustes` | Abrir los ajustes avanzados |
| `/tf test` | Probar la conexión |
| `/tf diagnostico` | Consultar contadores de diagnóstico |
| `/tf diccionario` | Abrir el diccionario local |
| `/tf privacidad` | Consultar la información de privacidad |
| `/tf privacidad off` | Detener nuevas solicitudes externas del addon |

## 7. Solución de problemas

| Problema | Qué comprobar |
| --- | --- |
| No aparece el addon | Revisa la ruta del archivo `.toc`, evita carpetas duplicadas y comprueba la lista de addons del juego. |
| No abre la aplicación de Windows | Extrae el ZIP completo, verifica la integridad y comprueba que `_internal` y `Art` estén junto al EXE. |
| Inicio automático no detecta WoW | Comprueba el nombre del archivo ejecutable en el Administrador de tareas y añádelo a Clientes_WoW.txt. Desactiva y vuelve a activar el monitor. |
| No conecta con el juego | Confirma que el programa está abierto, deja libre la esquina superior izquierda de WoW y usa `/tf test` fuera de combate. |
| Solo funciona el diccionario | Revisa la autorización en línea y la opción Siempre sin conexión. |
| No traduce o tarda | Comprueba los idiomas, la conexión a Internet, el servicio seleccionado y la cola. Prueba fuera de combate. |
| No abre Ajustes de Windows | Si aparece `AutoTranslateForever-settings-error.txt`, revisa el contenido antes de adjuntarlo a una incidencia. |

## 8. Actualizar desde TranslateForever (opcional)

Con WoW cerrado, haz una copia de seguridad de las SavedVariables. Si quieres conservar la configuración de TranslateForever, copia (no elimines):

`WTF/Account/<cuenta>/SavedVariables/TranslateForever.lua`

a:

`WTF/Account/<cuenta>/SavedVariables/AutoTranslateForever.lua`

Si el destino existe, guarda una copia antes. No mezcles ambos archivos. Para una instalación nueva no es necesario hacer este paso. Antes de actualizar Windows, guarda también una copia privada de `config.json` (menú > Abrir archivo de ajustes).

## 9. Ayuda y privacidad

- [Descargas y actualizaciones](https://github.com/grafink-svg/AutoTranslateForever/releases)
- [Comunicar un problema](https://github.com/grafink-svg/AutoTranslateForever/issues)
- [Aviso de privacidad](PRIVACIDAD.md)

La traducción en línea puede enviar textos a Google Translate o al proveedor elegido (Google puede actuar como respaldo). No compartas mensajes privados sin permiso ni publiques claves API, configuraciones, capturas o registros sin revisarlos. La versión 1.3.5 ha superado las pruebas simuladas de preparación y retorno automático corto. El mantenedor ha probado la versión en su instalación de WoW Forever y Windows: durante el combate, la devolución de mensajes puede aplazarse y después reanudarse; no observó problemas de movimiento ni de habilidades durante las pruebas realizadas. Esto no garantiza el comportamiento en todas las situaciones. En 1.3.3, se ha probado la recuperación de combate en una simulación Lua. El mantenedor ha confirmado que la traducción funciona durante el combate y que el traductor se inicia automáticamente al abrir WoW, incluso después de cerrarlo manualmente o apagar y volver a iniciar el equipo; la versión Windows 1.3.5 añade la capa de devolución automática al motor existente. Para el addon 1.3.6 basta con conservar Windows 1.3.5. La exclusión de hermandad y oficiales pasó las pruebas simuladas; falta probarla en el juego real.

**Mantenimiento:** grafink-svg (GitHub) / o0_loko_0o (CurseForge).  
Edición independiente basada en TranslateForever, de PlusWorks Studio (MIT). No afiliada a PlusWorks Studio ni a Blizzard.
