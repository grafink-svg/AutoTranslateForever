# AutoTranslate Forever — Installation guide

[Guía de instalación en español](INSTALL_ES.md)

**Version 1.3.2 (Beta)** · WoW Forever Classic Plus · Target client 1.60.1 (71346), interface 16001.

> **IMPORTANT:** AutoTranslate Forever consists of a WoW addon and a portable companion application for 64-bit Windows. For online translation, you must open the Windows application before each play session if it is not already running. Installing the addon through CurseForge does not install or launch the Windows application.

## 1. Download the files

On [GitHub Releases](https://github.com/grafink-svg/AutoTranslateForever/releases) you will find:

- `AutoTranslate_Forever_Addon_1.3.2.zip`: in-game addon. If you already installed it through CurseForge, you do not need to install it again.
- `AutoTranslate_Forever_Windows_1.3.2.zip`: Windows companion application.
- `SHA256SUMS.txt`: ZIP file checksums.

Download files only from the official project pages. The customized executable is not digitally signed; verify its SHA-256 checksum and scan the files with your usual security software. Do not disable your antivirus. Check your server's rules on external applications and keyboard automation before using the software.

## 2. Install the WoW addon

1. Close World of Warcraft completely.
2. If the original `TranslateForever` addon is installed, move its folder outside `Interface\AddOns`. Do not run both versions at the same time.
3. Locate your WoW Forever installation folder and open `Interface\AddOns`.
4. Extract the addon ZIP there. If you installed it through CurseForge, check that the folder already exists.
5. The correct folder structure is:

```text
WoW Forever/
└── Interface/
    └── AddOns/
        └── AutoTranslateForever/
            ├── AutoTranslateForever.toc
            ├── Core.lua
            └── ...
```

Avoid nesting a second `AutoTranslateForever` folder inside the first one. When you launch the game, confirm that the addon is listed and enabled.

## 3. Set up the Windows application

1. Close any previous instances of TranslateForever or AutoTranslate Forever.
2. Right-click `AutoTranslate_Forever_Windows_1.3.2.zip` and select **Extract All**.
3. Keep the extracted folder in a permanent location outside `Interface\AddOns`, for example in Documents.
4. Keep every included file and folder together. The main structure should look like this:

```text
AutoTranslateForever/
├── AutoTranslateForever.exe
├── _internal/
├── Art/
├── Personalizacion.py
├── LEEME.txt
└── LICENSE
```

5. Double-click the **AutoTranslateForever.exe** icon. If Windows hides file extensions, it will appear as **AutoTranslateForever**, with the file type Application.

**Do not run the application directly from the ZIP or copy only the EXE file.** It is a portable application and does not require an installer, but its supporting files must stay together.

### Create a desktop shortcut (recommended)

With the application open, right-click its window and look for the option to add shortcuts to the desktop and Start menu (**Añadir accesos directos al escritorio y al menú Inicio** in Spanish).

Alternatively, in File Explorer, right-click `AutoTranslateForever.exe` and select **Send to > Desktop (create shortcut)**. On Windows 11, you may need to select **Show more options** first.

You can now launch the translator by double-clicking its desktop icon. If you move the application folder, update the shortcut.

## 4. Initial configuration

1. Open AutoTranslate Forever in Windows.
2. Launch WoW Forever and log in to your character.
3. On the addon's first launch, read the privacy notice. Select the authorization option if you accept online translation, or **Local only** (Solo local) to use the dictionary without sending texts to the companion application.
4. Type `/tf` in the game chat and open Settings (Ajustes). Check your languages:
   - **My language (Mi idioma):** Spanish, or your preferred language.
   - **Game language (Idioma del juego):** English.
5. In the Windows application's settings, check your selected translation service. Google Translate does not require an API key. Other services may require their own configuration.
6. For online translation, ensure the always-offline option (Siempre sin conexión) is disabled.
7. Outside combat, type `/tf test` to check the connection. Keep the top-left corner of the WoW window unobstructed; the Windows application reads requests from that area.

Without online authorization, the connection test sends only a diagnostic signal, not chat text.

## 5. What to do every time you play

1. Double-click the **AutoTranslate Forever** desktop icon if the application is not already running.
2. Launch WoW Forever.
3. Keep the translator running in the background throughout the session. You can minimize or hide it.
4. If needed, check the connection with `/tf test`.
5. To stop the application completely, use its right-click menu and select the option to exit completely (Cerrar completamente).

If your version shows the option to start with Windows (Iniciar con Windows), you can enable it voluntarily to avoid starting the translator manually. After restarting Windows, verify that it works on your computer.

## 6. Basic in-game use

- Automatic incoming translation is intended for party and raid chat, including leader messages and raid warnings, when online translation has been authorized.
- On new installations, **Enter** translates what you type and **Shift + Enter** sends the original message. This behavior can be changed in Settings; existing preferences are preserved.
- You can recall the Windows application using the Windows button in the chat or by right-clicking the minimap icon.
- During combat, the game client may restrict reading messages and returning translations to the chat. If messages can be read, translations may appear in the Windows application instead.

| Command | Function |
| --- | --- |
| `/tf` | Open the main window |
| `/tf ajustes` | Open advanced settings |
| `/tf test` | Test the connection |
| `/tf diagnostico` | View diagnostic counters |
| `/tf diccionario` | Open the local dictionary |
| `/tf privacidad` | View privacy information |
| `/tf privacidad off` | Stop new external requests from the addon |

## 7. Troubleshooting

| Problem | What to check |
| --- | --- |
| Addon is missing | Check the `.toc` file path, avoid nested duplicate folders, and check the in-game addon list. |
| Windows application will not open | Extract the entire ZIP, verify its integrity, and check that `_internal` and `Art` are next to the EXE. |
| Cannot connect to the game | Confirm the companion application is running, keep WoW's top-left corner unobstructed, and run `/tf test` outside combat. |
| Only the dictionary works | Check online authorization and the always-offline option. |
| Translation fails or is slow | Check language settings, internet connection, translation service, and queue. Test outside combat. |
| Windows Settings will not open | If `AutoTranslateForever-settings-error.txt` appears, review its contents before attaching it to an issue. |

## 8. Migrating from TranslateForever (optional)

With WoW closed, back up your SavedVariables. To preserve your TranslateForever settings, copy (do not delete):

`WTF/Account/<account>/SavedVariables/TranslateForever.lua`

to:

`WTF/Account/<account>/SavedVariables/AutoTranslateForever.lua`

If the destination exists, back it up first. Do not merge the two files. For a fresh installation, skip this step. Before updating the Windows application, also make a private backup of `config.json` (right-click menu > open settings file).

## 9. Support and privacy

- [Downloads and updates](https://github.com/grafink-svg/AutoTranslateForever/releases)
- [Report an issue](https://github.com/grafink-svg/AutoTranslateForever/issues)
- [Privacy notice (Spanish)](PRIVACIDAD.md)

Online translation may send texts to Google Translate or your selected provider (Google may be used as a fallback). Do not share private messages without permission or publish API keys, configuration files, screenshots, or logs without reviewing them. Version 1.3.2 is a beta; the package documents combat limitations and pending real-world tests of the customized executable and initial privacy prompt.

**Maintained by:** grafink-svg (GitHub) / o0_loko_0o (CurseForge).  
Independent edition based on TranslateForever by PlusWorks Studio (MIT). Not affiliated with PlusWorks Studio or Blizzard.
