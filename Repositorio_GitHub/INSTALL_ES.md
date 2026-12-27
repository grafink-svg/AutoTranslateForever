# AutoTranslate Forever — Guía de instalación

[English installation guide](INSTALL_EN.md)

**Versión 1.3.2 (Beta)** · WoW Forever Classic Plus · Cliente objetivo 1.60.1 (71346), interfaz 16001.

> **IMPORTANTE:** AutoTranslate Forever consta de un addon para WoW y una aplicación complementaria portátil para Windows de 64 bits. Para utilizar la traducción en línea, debes abrir la aplicación de Windows en cada sesión de juego si no está ya ejecutándose. Instalar el addon desde CurseForge no instala ni inicia el programa de Windows.

## 1. Descargar los archivos

En [GitHub Releases](https://github.com/grafink-svg/AutoTranslateForever/releases) encontrarás:

- `AutoTranslate_Forever_Addon_1.3.2.zip`: addon del juego. Si ya lo instalaste desde CurseForge, no necesitas instalarlo otra vez.
- `AutoTranslate_Forever_Windows_1.3.2.zip`: aplicación complementaria para Windows.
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
2. Pulsa con el botón derecho sobre `AutoTranslate_Forever_Windows_1.3.2.zip` y elige **Extraer todo**.
3. Guarda la carpeta extraída en un lugar permanente, separado de `Interface\AddOns`. Por ejemplo, en Documentos.
4. Conserva todos los archivos y carpetas que contiene. La estructura principal debe quedar así:

```text
AutoTranslateForever/
├── AutoTranslateForever.exe
├── _internal/
├── Art/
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

## 5. Qué hacer cada vez que vayas a jugar

1. Haz doble clic en el icono de **AutoTranslate Forever** del escritorio si aún no está abierto.
2. Inicia WoW Forever.
3. Deja el traductor ejecutándose en segundo plano durante toda la sesión. Puedes minimizarlo u ocultarlo.
4. Comprueba la conexión si es necesario con `/tf test`.
5. Para finalizar el programa por completo, utiliza su menú de clic derecho y selecciona **Cerrar completamente**.

Si en tu versión aparece la opción **Iniciar con Windows (aparece al iniciar el juego)**, puedes activarla voluntariamente para evitar la apertura manual. Comprueba después de reiniciar Windows que funciona en tu equipo.

## 6. Uso básico dentro del juego

- La traducción automática entrante está prevista para grupo y banda, incluidos líderes y avisos, cuando la traducción en línea está autorizada.
- En instalaciones nuevas, **Enter** traduce lo que escribes y **Mayús + Enter** envía el mensaje original. Puedes cambiar este comportamiento en Ajustes; tus preferencias anteriores se conservan.
- Puedes recuperar la ventana de Windows mediante el botón Windows del chat o pulsando con el botón derecho en el icono del minimapa.
- En combate, el cliente puede limitar la lectura de mensajes y la devolución de traducciones al chat; cuando es posible leerlos, la traducción puede mostrarse en la aplicación de Windows.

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

La traducción en línea puede enviar textos a Google Translate o al proveedor elegido (Google puede actuar como respaldo). No compartas mensajes privados sin permiso ni publiques claves API, configuraciones, capturas o registros sin revisarlos. La versión 1.3.2 es beta; el paquete documenta limitaciones en combate y pruebas pendientes del ejecutable personalizado y del aviso inicial.

**Mantenimiento:** grafink-svg (GitHub) / o0_loko_0o (CurseForge).  
Edición independiente basada en TranslateForever, de PlusWorks Studio (MIT). No afiliada a PlusWorks Studio ni a Blizzard.
