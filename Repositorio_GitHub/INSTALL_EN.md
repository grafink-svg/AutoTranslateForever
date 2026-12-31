# AutoTranslate Forever — Installation guide

[Guía de instalación en español](INSTALL_ES.md)

**Addon 1.3.6 (Beta) · Windows 1.3.5** · WoW Forever Classic Plus · Target client 1.60.1 (71346), interface 16001.

> **IMPORTANT:** AutoTranslate Forever consists of a WoW addon and a portable companion application for 64-bit Windows. Online translation requires the Windows application. You can enable automatic startup once (section 5). Installing the addon through CurseForge does not install or launch the Windows application.

## 1. Download the files

On [GitHub Releases](https://github.com/grafink-svg/AutoTranslateForever/releases) you will find:

- `AutoTranslate_Forever_Addon_1.3.6.zip`: in-game addon. If you already installed it through CurseForge, you do not need to install it again.
- `AutoTranslate_Forever_Windows_1.3.5.zip`: Windows companion application.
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
2. Right-click `AutoTranslate_Forever_Windows_1.3.5.zip` and select **Extract All**.
3. Keep the extracted folder in a permanent location outside `Interface\AddOns`, for example in Documents.
4. Keep every included file and folder together. The main structure should look like this:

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

## 5. Automatic startup when opening WoW (new)

1. Close the older application. If its **Start with Windows** option was enabled, disable it to avoid starting a copy in another folder.
2. In your permanent Windows 1.3.5 folder, double-click **Inicio_automatico.vbs** and confirm activation.
3. The small monitor starts when you sign in to Windows. It periodically checks for the WoW process and starts AutoTranslateForever.exe if no running instance is detected. If the companion closes while you play, it attempts to reopen it within seconds.
4. Start WoW normally. The in-game Windows chat icon shows/hides the companion when running. If it has just closed, wait for the monitor to reopen it, then use the icon.
5. To disable the monitor, run **Desactivar_inicio_automatico.vbs**; you can then exit the companion completely.

The monitor is optional, per-user, and requires no administrator privileges. It does not capture the screen, read chat, send keystrokes or access the internet. It requires Windows Script Host and WMI. If unavailable, use the application's existing Start with Windows menu option or start it manually. For clients with a different executable name, add the exact filename to `Clientes_WoW.txt`, disable and re-enable the monitor. If you move the Windows folder, re-enable startup from its new location.

## 6. Basic in-game use

- Guild and officer chat remain native and are not translated by the addon.
- Automatic incoming translation covers party, raid and whispers, including leaders and raid warnings. To allow automatic online whispers, also enable Automatic online whispers in Settings or type /tf whispers on.
- On new installations, **Enter** translates what you type and **Shift + Enter** sends the original message. This behavior can be changed in Settings; existing preferences are preserved.
- You can recall the Windows application using the Windows button in the chat or by right-clicking the minimap icon.
- Online translations are prepared in Windows without keyboard input. The result is displayed in its window and returns automatically to the game chat while the character is stationary, out of combat, and not typing. A return grant lasts at most 0.55 seconds per attempt (up to three spaced attempts); movement or combat withdraws it. A keystroke coinciding with this brief window may still be lost, since return uses the game's clipboard and keyboard. While moving or in combat, online results appear in Windows and local results in chat; automatic keyboard return is not attempted. The client can hide messages that cannot be translated.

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
| Automatic startup does not detect WoW | Check the game's exact executable name in Task Manager, add it to Clientes_WoW.txt, then disable and re-enable the monitor. |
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

Online translation may send texts to Google Translate or your selected provider (Google may be used as a fallback). Do not share private messages without permission or publish API keys, configuration files, screenshots, or logs without reviewing them. Version 1.3.5 passed simulated Lua/Python tests of two-stage preparation and short return grants. The maintainer tested it in their own WoW Forever and Windows installation: during combat, chat returns can be delayed and then resume, and no movement or ability interruption was observed in the reported tests. Other configurations and situations are not guaranteed. In 1.3.3, combat recovery was tested in a Lua simulation. The maintainer confirmed that translation works during combat and that the companion starts automatically when WoW launches, including after closing it manually or shutting down and starting the computer again; Windows 1.3.5 adds the return layer to the existing engine. Addon 1.3.6 uses the unchanged Windows 1.3.5 companion. Guild and officer exclusion passed simulated tests; in-game verification is pending.

**Maintained by:** grafink-svg (GitHub) / o0_loko_0o (CurseForge).  
Independent edition based on TranslateForever by PlusWorks Studio (MIT). Not affiliated with PlusWorks Studio or Blizzard.
