# ASF Achievement Unlocker Script

PowerShell script for **ArchiSteamFarm (ASF)** + **ASFAchievementManager** plugin.

Originally made for personal use, later shared because it turned out to be useful for others.

![](https://i.imgur.com/dIixheV.png)
---

## What this script can do

- Remote LAN control from the HTML page
- Manage multiple ASF bots
- Scan your Steam library for games with incomplete achievements 
- Unlock achievements in games that are not 100% completed
- Unlock achievements by AppID(s) — one game or many
- Unlock achievements in all games that have
- Farm playtime on selected games (you choose AppIDs and duration)
- Farm playtime on your **ALL** library in safe chunks (lower chance of bot disconnects)
- Take an **Inventory Snapshot** with real Steam Market prices in the currency you select  
- Generate an **HTML stats report**
- Optional **LAN stats server** (toggle in menu; default off; port configurable, default `6996`) so devices on the same network can open the report in a browser
- Blacklist — permanently skip certain AppIDs
- Server-side problem list — games where `aset` failed multiple times
- Pause / Resume / Stop during long operations (`P` / `R` / `S`) — pause actually stops the game in Steam
- Auto-resume ASF bot if it goes offline/disabled
- Saves settings (bot names, SteamID64, API key, options) in a local config file

### Important limitations

- **Server-side achievements** cannot be unlocked (this is a Steam limitation).
- `ASFAchievementManager` often does **not** work on:
  - many demos
  - deleted / delisted games
  - some free-to-play titles
  - certain unavailable apps  
  This is a limitation of the plugin / Steam, not of the script.
- The script does **not** need the Steam client to be running to read your library (it uses the Steam Web API).
- Inventory pricing is intentionally slow on large inventories (one market request per unique item, with delays) to reduce Steam rate limits / temporary blocks.
- The LAN stats server only works while the script is running and only if you enable it in the menu.

---

## Requirements

- Windows
- PowerShell 5.1 (pre-installed on modern Windows)
- [ArchiSteamFarm](https://github.com/JustArchiNET/ArchiSteamFarm/) (tested with **6.3.11.7** — newer versions may have plugin compatibility issues)
- [ASFAchievementManager](https://github.com/CatPoweredPlugins/ASFAchievementManager) plugin
- Steam Web API Key → https://steamcommunity.com/dev/apikey
- Your SteamID64
- ASF bot name(s) with IPC enabled

---

## Feedback & Ideas

If you have ideas for **new features** that:
- do **not** require cookies / browser login
- do **not** need paid third-party APIs  

- please open an **Issue**. Thank you!

---

## Disclaimer

The script is provided **"as is"**, without any warranty.  
You use it at your own risk. The author is not responsible for any account restrictions, data loss, or other consequences.

---

## Support the author

If you want to say thank you:

**Monero (XMR)**  
`48dxkpCcccvHuqdwbV5vhW7fXuzJSCA82PWDc5x2UWzQTiG3W8y3cr2fWrpN1KnBhoNho5UoibGMv1x6x9ByX6yZJDtzitD`

**Steam trade offer**  
https://steamcommunity.com/tradeoffer/new/?partner=132944342&token=YEz32HEo

---

## Instructions

<details>
<summary><b>English</b></summary>

1. Download ASF version 6.3.11.7 (the plugin didn't work on newer versions, so I use this one) ([Link](https://github.com/JustArchiNET/ArchiSteamFarm/)) and configure it.
2. Download the ASFAchievementManager plugin ([Link](https://github.com/CatPoweredPlugins/ASFAchievementManager)).
3. Make sure IPC is enabled in ASF and your bot is online.
4. Download this script and put it in any folder.
5. In that folder open a terminal (right-click → “Open in Terminal” / “Open PowerShell window here”).
6. Paste the command `powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1` into the terminal.
7. On the first launch the script will ask you for: ASF bot name(s), SteamID64, Steam Web API Key.
These values are saved in asf_manager_config.json so you don’t have to enter them every time.
8. Choose your desired function and enjoy! :)
</details>

<details>
<summary><b>Chinese (中文)</b></summary>

1. 下载 ASF 版本 6.3.11.7（在最新版本上我的插件不工作，所以我使用这个版本）([链接](https://github.com/JustArchiNET/ArchiSteamFarm/)）并进行配置。
2. 下载 ASFAchievementManager 插件 ([链接](https://github.com/CatPoweredPlugins/ASFAchievementManager))。
3. 确保在 ASF 中启用 IPC，并且你的机器人处于在线状态。
4. 下载此脚本并将其放入任意文件夹。
5. 在该文件夹中打开终端（右键 → “Open in Terminal” / “Open PowerShell window here”）。
6. 将命令 powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1 粘贴到终端中。
7. 首次运行时，脚本会要求你输入：ASF 机器人名称、SteamID64、Steam Web API Key。这些值会保存在 asf_manager_config.json 中，因此你不必每次都重新输入。
8. 选择你需要的功能，尽情享用吧！:)
</details>

<details>
<summary><b>Japanese (日本語)</b></summary>

1. ASFバージョン6.3.11.7をダウンロード（最新バージョンではプラグインが動作しなかったため、このバージョンを使用しています）([リンク](https://github.com/JustArchiNET/ArchiSteamFarm/)) と設定します。
2. ASFAchievementManagerプラグインをダウンロード ([リンク](https://github.com/CatPoweredPlugins/ASFAchievementManager))。
3. ASFでIPCが有効になっていて、ボットがオンラインであることを確認してください。
4. このスクリプトをダウンロードして、任意のフォルダに入れてください。
5. そのフォルダでターミナルを開きます（右クリック → 「Open in Terminal」/「Open PowerShell window here」）。
6. ターミナルに powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1 のコマンドを貼り付けます。
7. 初回起動時に、スクリプトが次の情報を尋ねます：ASFボット名、SteamID64、Steam Web API Key。これらの値は asf_manager_config.json に保存されるので、毎回入力する必要はありません。
8. 好きな機能を選んで、お楽しみください！:)
</details>

<details>
<summary><b>Korean (한국어)</b></summary>

1. ASF 버전 6.3.11.7을 다운로드합니다 (최신 버전에서는 플러그인이 작동하지 않아 이 버전을 사용합니다) ([링크](https://github.com/JustArchiNET/ArchiSteamFarm/)) 및 설정합니다.
2. ASFAchievementManager 플러그인을 다운로드합니다 ([링크](https://github.com/CatPoweredPlugins/ASFAchievementManager)).
3. ASF에서 IPC가 활성화되어 있고 봇이 온라인 상태인지 확인하세요.
4. 이 스크립트를 다운로드하여 원하는 폴더에 넣으세요.
5. 해당 폴더에서 터미널을 여세요(마우스 오른쪽 클릭 → “Open in Terminal” / “Open PowerShell window here”).
6. 터미널에 powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1 명령을 붙여넣으세요.
7. 처음 실행하면 스크립트가 다음 값을 입력하라고 요청합니다: ASF 봇 이름, SteamID64, Steam Web API Key. 이 값들은 asf_manager_config.json에 저장되므로 매번 입력할 필요가 없습니다.
8. 원하는 기능을 선택하고 즐기세요! :)
</details>

<details>
<summary><b>Spanish (Español)</b></summary>

1. Descarga la versión ASF 6.3.11.7 (el plugin no funcionaba en las versiones más recientes, por lo que uso esta) ([Enlace](https://github.com/JustArchiNET/ArchiSteamFarm/)) y configúrala.
2. Descarga el plugin ASFAchievementManager ([Enlace](https://github.com/CatPoweredPlugins/ASFAchievementManager)).
3. Asegúrate de que IPC esté habilitado en ASF y de que tu bot esté en línea.
4. Descarga este script y colócalo en cualquier carpeta.
5. En esa carpeta, abre una terminal (clic derecho → “Open in Terminal” / “Open PowerShell window here”).
6. Pega el comando powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1 en la terminal.
7. En el primer inicio, el script te pedirá: nombre(s) del bot de ASF, SteamID64, Steam Web API Key. Estos valores se guardan en asf_manager_config.json, así que no tendrás que volver a introducirlos cada vez.
8. ¡Elige la función que quieras y disfrútala! :)
</details>

<details>
<summary><b>French (Français)</b></summary>

1. Téléchargez la version ASF 6.3.11.7 (le plugin ne fonctionnait pas sur les versions les plus récentes, j'utilise donc celle-ci) ([Lien](https://github.com/JustArchiNET/ArchiSteamFarm/)) et configurez-la.
2. Téléchargez le plugin ASFAchievementManager ([Lien](https://github.com/CatPoweredPlugins/ASFAchievementManager)).
3. Assurez-vous que IPC est activé dans ASF et que votre bot est en ligne.
4. Téléchargez ce script et placez-le dans n'importe quel dossier.
5. Dans ce dossier, ouvrez un terminal (clic droit → « Open in Terminal » / « Open PowerShell window here »).
6. Collez la commande powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1 dans le terminal.
7. Au premier lancement, le script vous demandera : le(s) nom(s) du bot ASF, le SteamID64, la clé Steam Web API Key. Ces valeurs sont enregistrées dans asf_manager_config.json, vous n'aurez donc pas à les saisir à chaque fois.
8. Choisissez la fonction souhaitée et profitez-en ! :)
</details>

<details>
<summary><b>Portuguese (Português)</b></summary>

1. Baixe a versão ASF 6.3.11.7 (o plugin não funcionava nas versões mais recentes, por isso uso esta) ([Link](https://github.com/JustArchiNET/ArchiSteamFarm/)) e configure-a.
2. Baixe o plugin ASFAchievementManager ([Link](https://github.com/CatPoweredPlugins/ASFAchievementManager)).
3. Certifique-se de que o IPC está ativado no ASF e que o seu bot está online.
4. Baixe este script e coloque-o em qualquer pasta.
5. Nessa pasta, abra um terminal (clique com o botão direito → “Open in Terminal” / “Open PowerShell window here”).
6. Cole o comando powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1 no terminal.
7. Na primeira execução, o script vai pedir: nome(s) do bot do ASF, SteamID64, Steam Web API Key. Esses valores são salvos em asf_manager_config.json, então você não precisa digitá-los toda vez.
8. Escolha a função desejada e aproveite! :)
</details>

<details>
<summary><b>German (Deutsch)</b></summary>

1. Laden Sie die ASF-Version 6.3.11.7 herunter (das Plugin funktionierte in den neuesten Versionen nicht, daher verwende ich diese) ([Link](https://github.com/JustArchiNET/ArchiSteamFarm/)) und konfigurieren Sie es.
2. Laden Sie das ASFAchievementManager-Plugin herunter ([Link](https://github.com/CatPoweredPlugins/ASFAchievementManager)).
3. Stelle sicher, dass IPC in ASF aktiviert ist und dein Bot online ist.
4. Lade dieses Skript herunter und lege es in einen beliebigen Ordner.
5. Öffne in diesem Ordner ein Terminal (Rechtsklick → „Open in Terminal“ / „Open PowerShell window here“).
6. Füge den Befehl powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1 in das Terminal ein.
7. Beim ersten Start fragt dich das Skript nach: ASF-Bot-Name(n), SteamID64, Steam Web API Key. Diese Werte werden in asf_manager_config.json gespeichert, damit du sie nicht jedes Mal erneut eingeben musst.

8\. Wähle die gewünschte Funktion und viel Spaß! :)
</details>

<details>
<summary><b>Hindi (हिन्दी)</b></summary>

1. ASF संस्करण 6.3.11.7 डाउनलोड करें (नवीनतम संस्करणों में मेरा प्लगइन काम नहीं करता था, इसलिए मैं इस संस्करण का उपयोग करता हूँ) ([लिंक](https://github.com/JustArchiNET/ArchiSteamFarm/)) और इसे कॉन्फ़िगर करें।
2. ASFAchievementManager प्लगइन डाउनलोड करें ([लिंक](https://github.com/CatPoweredPlugins/ASFAchievementManager))।
3. सुनिश्चित करें कि ASF में IPC सक्षम है और आपका बॉट ऑनलाइन है।
4. यह स्क्रिप्ट डाउनलोड करें और इसे किसी भी फ़ोल्डर में रखें।
5. उस फ़ोल्डर में एक टर्मिनल खोलें (राइट-क्लिक → “Open in Terminal” / “Open PowerShell window here”)।
6. टर्मिनल में कमांड powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1 पेस्ट करें।
7. पहली बार चलाने पर स्क्रिप्ट आपसे ये माँगेगी: ASF बॉट का नाम (या नाम), SteamID64, Steam Web API Key। ये मान asf_manager_config.json में सहेजे जाते हैं, इसलिए आपको हर बार इन्हें दोबारा दर्ज नहीं करना पड़ेगा।
8. अपना वांछित फ़ंक्शन चुनें और आनंद लें! :)
</details>

<details>
<summary><b>Indonesian (Bahasa Indonesia)</b></summary>

1. Unduh versi ASF 6.3.11.7 (plugin saya tidak berfungsi pada versi terbaru, jadi saya menggunakan versi ini) ([Link](https://github.com/JustArchiNET/ArchiSteamFarm/)) dan konfigurasinya.
2. Unduh plugin ASFAchievementManager ([Link](https://github.com/CatPoweredPlugins/ASFAchievementManager)).
3. Pastikan IPC diaktifkan di ASF dan bot Anda online.
4. Unduh skrip ini dan letakkan di folder mana pun.
5. Di folder tersebut, buka terminal (klik kanan → “Open in Terminal” / “Open PowerShell window here”).
6. Tempel perintah powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1 ke dalam terminal.
7. Saat pertama kali dijalankan, skrip akan meminta: nama bot ASF, SteamID64, Steam Web API Key. Nilai-nilai ini disimpan di asf_manager_config.json sehingga Anda tidak perlu memasukkannya setiap kali.
8. Pilih fungsi yang Anda inginkan dan nikmati! :)
</details>

<details>
<summary><b>Arabic (العربية)</b></summary>
1. قم بتنزيل إصدار ASF 6.3.11.7 (لم تكن الإضافة تعمل في الإصدارات الأحدث، لذا أستخدم هذا الإصدار) (الرابط) وقم بإعداده.
2. قم بتنزيل إضافة ASFAchievementManager (الرابط).
3. تأكد من تفعيل IPC في ASF وأن البوت متصل بالإنترنت.
4. قم بتنزيل هذا السكربت وضعه في أي مجلد.
5. افتح الطرفية داخل ذلك المجلد (انقر بالزر الأيمن ← “Open in Terminal” / “Open PowerShell window here”).
6. الصق الأمر powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1 في الطرفية.
7. عند التشغيل الأول سيطلب منك السكربت: اسم (أسماء) بوت ASF، وSteamID64، وSteam Web API Key. تُحفظ هذه القيم في asf_manager_config.json حتى لا تضطر إلى إدخالها في كل مرة.
8. اختر الوظيفة التي تريدها واستمتع! :)
</details>

<details>
<summary><b>Russian (Русский)</b></summary>

1. Скачать ASF версии 6.3.11.7 (на последних версиях у меня плагин не работал, поэтому я использую эту версию) ([Ссылка](https://github.com/JustArchiNET/ArchiSteamFarm/)) и настроить его.
2. Скачать плагин ASFAchievementManager ([Ссылка](https://github.com/CatPoweredPlugins/ASFAchievementManager)).
3. Убедитесь, что IPC включён в ASF и ваш бот онлайн.
4. Скачайте этот скрипт и поместите его в любую папку.
5. В этой папке откройте терминал (правый клик → «Open in Terminal» / «Open PowerShell window here»).
6. Вставьте команду powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1 в терминал.
7. При первом запуске скрипт запросит: имя(на) ботов ASF, SteamID64, Steam Web API Key. Эти значения сохраняются в asf_manager_config.json, поэтому вводить их каждый раз не нужно.
8. Выберите нужную функцию и наслаждайтесь! :)
</details>

<details>
<summary><b>Latin (Latine)</b></summary>

1. Versionem ASF 6.3.11.7 (in recentioribus versionibus plugin mihi non operabatur, ideo hanc versionem utor) ex hoc loco transfer (https://github.com/JustArchiNET/ArchiSteamFarm/) et eam configura.
2. Plugin ASFAchievementManager transfer (https://github.com/CatPoweredPlugins/ASFAchievementManager).
3. Certa ut IPC in ASF sit activum et bot tuus in linea sit.
4. Hoc scriptum recipe et in quamvis folder pone.
5. In illo folder terminal aperi (dexter click → "Open in Terminal" / "Open PowerShell window here").
6. Mandatum powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1 in terminal pone.
7. In primo lancio scriptum te rogabit: nomina bot(orum) ASF, SteamID64, Steam Web API Key. Haec valores in asf_manager_config.json servantur, ut non omni tempore iterum intres.
8. Munus quod vis elige et fruere! :)
</details>
