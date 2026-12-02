# ASF Achievement Unlocker Script 🏆

Hello everyone! I originally created this script for myself using AI, but soon realized it could be useful to others as well, so I decided to share it here.

This is a **PowerShell 5.1** script for **ASF (ArchiSteamFarm)** using the **ASFAchievementManager** plugin. It allows you to:
*   Unlock achievements in games where they are currently locked (excluding server-side achievements).
*   Unlock achievements in all games within your library.
*   Unlock achievements in specific games.

**Key Features:**
*   **No Steam Client Needed:** Your entire library is fetched via an API request from the Valve server, so you don't need to have the Steam client open.
*   **Time Farming:** Farm hours for specific games or for your entire library at once.
*   **Quick Run:** Launch all games in your library for the shortest possible duration (considering limitations).
*   **Inventory Snapshot:** Take a snapshot of your inventory to compare prices in the future.

---

### 💡 Feedback & Ideas
If you have ideas for new functions that **do not use cookies** and **don't require logging into an account**, please write them in the **Issues** channel! :) 
*(Please don't suggest any paid APIs, such as those for saving prices from marketplaces where items are sold for real money).*

---

### ⚠️ Disclaimer
The script is provided **"as is"** without any warranties, express or implied. The author is not responsible for claims, damages, or other consequences related to its use.

---

### 💰 Support the Author
If you truly want to and are confident in your actions, you can help me financially by sending electronic money to my **XMR (Monero)** wallet:48dxkpCcccvHuqdwbV5vhW7fXuzJSCA82PWDc5x2UWzQTiG3W8y3cr2fWrpN1KnBhoNho5UoibGMv1x6x9ByX6yZJDtzitD

---

## 📖 Instructions

<details>
<summary><b>English</b></summary>

1. Download ASF version 6.3.11.7 (the plugin didn't work on newer versions, so I use this one) ([Link](https://github.com/JustArchiNET/ArchiSteamFarm/)) and configure it.
2. Download the ASFAchievementManager plugin ([Link](https://github.com/CatPoweredPlugins/ASFAchievementManager)).
3. Download my script and extract it to a convenient location.
4. Right-click in an empty space in the script folder and select **Open in Terminal**.
5. Paste the command `powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1` into the terminal.
6. Choose your desired function and enjoy! :)
</details>

<details>
<summary><b>Chinese (中文)</b></summary>

1. 下载 ASF 版本 6.3.11.7（在最新版本上我的插件不工作，所以我使用这个版本）([链接](https://github.com/JustArchiNET/ArchiSteamFarm/)）并进行配置。
2. 下载 ASFAchievementManager 插件 ([链接](https://github.com/CatPoweredPlugins/ASFAchievementManager))。
3. 下载我的脚本并将其解压到您方便的地方。
4. 在脚本文件夹的空白处点击右键，选择 **Open in Terminal**。
5. 在终端中粘贴命令 `powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1`。
6. 选择您需要的函数并开始使用 :)
</details>

<details>
<summary><b>Japanese (日本語)</b></summary>

1. ASFバージョン6.3.11.7をダウンロード（最新バージョンではプラグインが動作しなかったため、このバージョンを使用しています）([リンク](https://github.com/JustArchiNET/ArchiSteamFarm/)) と設定します。
2. ASFAchievementManagerプラグインをダウンロード ([リンク](https://github.com/CatPoweredPlugins/ASFAchievementManager))。
3. 私のスクリプトをダウンロードし、便利な場所に解凍します。
4. スクリプトフォルダ内の空白部分を右クリックし、**Open in Terminal** を選択します。
5. ターミナルにコマンド `powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1` を貼り付けます。
6. 必要な機能を選択してお楽しみください :)
</details>

<details>
<summary><b>Korean (한국어)</b></summary>

1. ASF 버전 6.3.11.7을 다운로드합니다 (최신 버전에서는 플러그인이 작동하지 않아 이 버전을 사용합니다) ([링크](https://github.com/JustArchiNET/ArchiSteamFarm/)) 및 설정합니다.
2. ASFAchievementManager 플러그인을 다운로드합니다 ([링크](https://github.com/CatPoweredPlugins/ASFAchievementManager)).
3. 내 스크립트를 다운로드하고 원하는 위치에 압축을 풉니다.
4. 스크립트 폴더의 빈 공간을 마우스 오른쪽 버튼으로 클릭하고 **Open in Terminal**을 선택합니다.
5. 터미널에 `powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1` 명령어를 붙여넣습니다.
6. 원하는 기능을 선택하고 사용하세요 :)
</details>

<details>
<summary><b>Spanish (Español)</b></summary>

1. Descarga la versión ASF 6.3.11.7 (el plugin no funcionaba en las versiones más recientes, por lo que uso esta) ([Enlace](https://github.com/JustArchiNET/ArchiSteamFarm/)) y configúrala.
2. Descarga el plugin ASFAchievementManager ([Enlace](https://github.com/CatPoweredPlugins/ASFAchievementManager)).
3. Descarga mi script y extráelo en una ubicación conveniente.
4. Haz clic derecho en un espacio vacío de la carpeta del script y selecciona **Open in Terminal**.
5. Pega el comando `powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1` en la terminal.
6. Elige la función que desees y ¡disfruta! :)
</details>

<details>
<summary><b>French (Français)</b></summary>

1. Téléchargez la version ASF 6.3.11.7 (le plugin ne fonctionnait pas sur les versions les plus récentes, j'utilise donc celle-ci) ([Lien](https://github.com/JustArchiNET/ArchiSteamFarm/)) et configurez-la.
2. Téléchargez le plugin ASFAchievementManager ([Lien](https://github.com/CatPoweredPlugins/ASFAchievementManager)).
3. Téléchargez mon script et décompressez-le dans un endroit pratique.
4. Faites un clic droit sur un espace vide dans le dossier du script et sélectionnez **Open in Terminal**.
5. Collez la commande `powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1` dans le terminal.
6. Choisissez la fonction souhaitée et profitez-en ! :)
</details>

<details>
<summary><b>Portuguese (Português)</b></summary>

1. Baixe a versão ASF 6.3.11.7 (o plugin não funcionava nas versões mais recentes, por isso uso esta) ([Link](https://github.com/JustArchiNET/ArchiSteamFarm/)) e configure-a.
2. Baixe o plugin ASFAchievementManager ([Link](https://github.com/CatPoweredPlugins/ASFAchievementManager)).
3. Baixe meu script e extraia-o para um local conveniente.
4. Clique com o botão direito em um espaço vazio na pasta do script e selecione **Open in Terminal**.
5. Cole o comando `powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1` no terminal.
6. Escolha a função desejada e aproveite! :)
</details>

<details>
<summary><b>German (Deutsch)</b></summary>

1. Laden Sie die ASF-Version 6.3.11.7 herunter (das Plugin funktionierte in den neuesten Versionen nicht, daher verwende ich diese) ([Link](https://github.com/JustArchiNET/ArchiSteamFarm/)) und konfigurieren Sie es.
2. Laden Sie das ASFAchievementManager-Plugin herunter ([Link](https://github.com/CatPoweredPlugins/ASFAchievementManager)).
3. Laden Sie mein Skript herunter und entpacken Sie es an einem bequemen Ort.
4. Klicken Sie mit der rechten Maustaste auf eine freie Stelle im Skriptordner und wählen Sie **Open in Terminal**.
5. Fügen Sie den Befehl `powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1` in das Terminal ein.
6. Wählen Sie die gewünschte Funktion aus und genießen Sie es! :)
</details>

<details>
<summary><b>Hindi (हिन्दी)</b></summary>

1. ASF संस्करण 6.3.11.7 डाउनलोड करें (नवीनतम संस्करणों में मेरा प्लगइन काम नहीं करता था, इसलिए मैं इस संस्करण का उपयोग करता हूँ) ([लिंक](https://github.com/JustArchiNET/ArchiSteamFarm/)) और इसे कॉन्फ़िगर करें।
2. ASFAchievementManager प्लगइन डाउनलोड करें ([लिंक](https://github.com/CatPoweredPlugins/ASFAchievementManager))।
3. मेरे स्क्रिप्ट को डाउनलोड करें और इसे अपनी पसंद की जगह पर अनज़िप करें।
4. स्क्रिप्ट फ़ोल्डर में खाली स्थान पर राइट-क्लिक करें और **Open in Terminal** चुनें।
5. टर्मिनल में कमांड `powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1` पेस्ट करें।
6. अपना पसंदीदा फंक्शन चुनें और आनंद लें :)
</details>

<details>
<summary><b>Indonesian (Bahasa Indonesia)</b></summary>

1. Unduh versi ASF 6.3.11.7 (plugin saya tidak berfungsi pada versi terbaru, jadi saya menggunakan versi ini) ([Link](https://github.com/JustArchiNET/ArchiSteamFarm/)) dan konfigurasinya.
2. Unduh plugin ASFAchievementManager ([Link](https://github.com/CatPoweredPlugins/ASFAchievementManager)).
3. Unduh skrip saya dan ekstrak ke lokasi yang nyaman bagi Anda.
4. Klik kanan pada area kosong di folder skrip dan pilih **Open in Terminal**.
5. Tempel perintah `powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1` ke terminal.
6. Pilih fungsi yang diinginkan dan selamat menikmati :)
</details>

<details>
<summary><b>Arabic (العربية)</b></summary>

١. قم بتنزيل إصدار ASF 6.3.11.7 (لم تكن الإضافة تعمل في الإصدارات الأحدث، لذا أستخدم هذا الإصدار) ([الرابط](https://github.com/JustArchiNET/ArchiSteamFarm/)) وقم بإعداده.
٢. قم بتنزيل إضافة ASFAchievementManager ([الرابط](https://github.com/CatPoweredPlugins/ASFAchievementManager)).
٣. قم بتنزيل السكربت الخاص بي وفك ضغطه في مكان مناسب لك.
٤. انقر بزر الماوس الأيمن على مساحة فارغة في مجلد السكربت واختر **Open in Terminal**.
٥. الصق الأمر `powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1` في الطرفية.
٦. اختر الوظيفة التي تريدها واستمتع :)
</details>

<details>
<summary><b>Russian (Русский)</b></summary>

1. Скачать ASF версии 6.3.11.7 (на последних версиях у меня плагин не работал, поэтому я использую эту версию) ([Ссылка](https://github.com/JustArchiNET/ArchiSteamFarm/)) и настроить его.
2. Скачать плагин ASFAchievementManager ([Ссылка](https://github.com/CatPoweredPlugins/ASFAchievementManager)).
3. Скачать мой скрипт и разорхивировать его в удобное для вас место.
4. Кликнуть правой кнопкой мыши по пустому месту в папке со скриптом и выбрать **Open in Terminal**.
5. Вставить команду `powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1` в терминал.
6. Выбрать нужную Вам функцию и пользоваться :)
</details>

<details>
<summary><b>Latin (Latine)</b></summary>

1. Versionem ASF 6.3.11.7 (in recentioribus versionibus plugin mihi non operabatur, ideo hanc versionem utor) ex hoc loco transfer (https://github.com/JustArchiNET/ArchiSteamFarm/) et eam configura.
2. Plugin ASFAchievementManager transfer (https://github.com/CatPoweredPlugins/ASFAchievementManager).
3. Scriptum meum transfer et in locum tibi commodum decomprime (extrahe).
4. In spatium vacuum in folio cum scripto dextro click fac et elige "Open in Terminal" (Aperi in Terminali).
5. In terminal insere mandatum: powershell -ExecutionPolicy Bypass -File .\unlock_achievements.ps1
6. Functionem tibi necessariam elige et utere :)
</details>
