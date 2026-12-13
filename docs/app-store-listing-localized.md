# App Store listing — localizations

Paste-ready metadata for six more App Store localizations. **Nothing here has
been submitted.** Drafted 2026-11-22 by Claude, not by native speakers;
revised 2026-12-13, also by Claude, to match the English 2.1.6 listing and to
read less like a translation. Have each one read by someone fluent before it
goes in: each locale opens with a "Check" line naming the terms Claude was
least sure of. Wrong keywords waste the field, and a clumsy description costs
conversions in exactly the market it was meant to win.

Why: the listing is still English only (iTunes lookup, 2026-12-13:
`languageCodesISO2A: ["EN"]`). Every localization adds its own subtitle and
100-character keyword field, which are what App Store search indexes, and its
own description for the people who land there. BetterDisplay ships its app in
38 languages; this only localizes the *listing*.

Rules these follow:

- **They go in with the version after 2.1.6.** 2.1.6 (26) went live on
  2026-12-08 with the English listing only, and App Store Connect adds a
  localization only to an editable version. The subtitle, keywords,
  promotional text and description describe the app as 2.1.6 ships it and
  carry over. **"What's New" translates the 2.1.6 notes** (the toolbox, for
  people coming from 1.1.8): replace it with a translation of the next
  version's English notes before submitting.
- **No prices.** Apple shows localized prices on the listing itself, and a
  hard-coded `$9.99` is wrong in every one of these storefronts. The
  description still names both purchases, the 14-day trial, the auto-renewal
  terms and which features are Pro — the substance of the 2.3.2 and 3.1.2
  rejections. No subtitle mentions "free" (Guideline 2.3.7; the captions are
  in the screenshots, which stay English).
- **Each says the app is in English.** The app ships English only; saying so
  up front is cheaper than a one-star review that says it.
- **English menu names in brackets.** The app's menus are English, so the
  description gives each tool's English menu name in brackets the first time
  it appears (`MenuTool` titles, checked 2026-12-13). The clipboard manager has
  no row of its own — it lives under Clipboard — so it gets none.
- **Focus keeps its English name** everywhere. Apple translates its own Focus
  modes as 集中モード, Fokus, Concentration, 집중 모드, 专注模式 and
  Concentración; a translated name for our work/break timer would read as
  Apple's feature.
- **Apple's own words.** Menu bar, Shortcuts, Screen Recording, Calendar,
  Bluetooth, Apple Account, Save and Copy use the names Apple uses in that
  language, so the listing matches what people see in System Settings.
- **Condensed, not line for line.** The English description is 3,980 of 4,000
  characters, and German, French and Spanish run longer than English. Each
  locale keeps every tool, the "which Macs" caveats, a short privacy and
  permissions paragraph and the pricing terms, and drops the asides.
- Keywords leave out words already in the name and subtitle, as in the English
  listing. App Store Connect counts characters, not bytes;
  `python3 scripts/check-listing-lengths.py docs/app-store-listing-localized.md`
  checks every field.

Name stays **MaxCandela** in every locale. Support, marketing and privacy URLs
are the English ones.

---

## Japanese (ja)

Check: 「画面収録」「システムオーディオ録音」 (the permission names in
System Settings on macOS 15/26), 「クリップボードマネージャー」 (long vowel or
not), and the keywords スクショ / 暗く / ブルーライト.

### Subtitle

```
メニューバーツールとXDR輝度ブースト
```

### Keywords

```
スクショ,スクリーンショット,クリップボード,履歴,スリープ防止,ポモドーロ,文字認識,OCR,QRコード,Bluetooth,音量,カレンダー,タイマー,明るさ,暗く,ブルーライト,HDR,世界時計
```

### Promotional text

```
27種類のMacツールを、メニューバーのアイコンひとつに。そのうち14種類は無料です。Proでは注釈付きスクリーンショット、クリップボードマネージャー、アプリごとの音量調整、XDR輝度ブーストが使えます。
```

### Description

```
MaxCandelaは、27種類のMacツールをメニューバーのアイコンひとつにまとめたアプリです。そのうち14種類は無料で、期限なく使えます。Proは14日間無料でお試しいただけます。

無料ツール
• スリープ防止（Keep Awake）：30分、数時間、またはオフにするまで、ディスプレイをスリープさせません。
• タイマー（Timer）とFocus：カウントダウンのほか、25/5・50/10・90/20分の作業と休憩のサイクルにも対応。残り時間はメニューバーに表示されます。
• 休憩リマインダー（Breaks）：画面を20〜60分使うたびに、20秒間遠くを見るよう知らせます。入力中のアプリからフォーカスを奪いません。
• クリップボードツール（Clipboard）：大文字・小文字の変換、行の並べ替え、URL・Base64、JSONの整形、SHA-256など。15件までの履歴も使えます。
• スクラッチパッド（Scratchpad）：入力したそばから保存される、浮かぶメモ。
• カラーピッカー（Color Picker）、ジェネレーター（Generate：UUID、パスワード、タイムスタンプ、コピーした内容のQRコードなど）、世界時計（World Clock）、月表示のカレンダー（Calendar）。
• サウンド（Sound）：オーディオ機器の切り替えとマイクのミュート。システム情報（System）：CPU、メモリ、ディスク、バッテリー、稼働時間、ローカルIP。
• デスクトップ（Desktop）：デスクトップのアイコンを隠したり、ノッチをメニューバーの黒い帯に溶け込ませたりできます。
• Extra Dim：明るさキーの最小値よりもさらに暗くします。すべてのMacで使えます。

Proツール
• スクリーンショット（Screenshot）：範囲・ウインドウ・画面全体を撮影し、矢印、四角形、テキスト、蛍光ペン、モザイク、黒塗り、切り抜きで注釈を付けて、コピーまたは保存できます。
• 画面上の文字のコピー（Copy Text from Screen）と、QRコード・バーコードの読み取り（Scan QR Code from Screen）。認識はMac上で行い、送信しません。
• クリップボードマネージャー：200件の履歴、検索、ピン留め、終了後も残す設定（オプション）。
• ファイルシェルフ（File Shelf）：ファイルを浮かぶシェルフに一時置き。画像のJPEG・PNG・HEICへの変換、リサイズ、位置情報の削除、PDFの結合ができます。新しいファイルの保存先は毎回ご自分で選べます。
• アプリごとの音量（App Volume）：消音から200%まで、アプリ単位で調整。
• Bluetooth：ペアリング済みのデバイスをワンクリックで接続・接続解除。
• 背景のウインドウを暗くする（Dim Background Windows）：最前面のアプリ以外のウインドウを暗くします。
• メニューバーアイコンを隠す（Hide Menu Bar Icons）：macOS 26以前。
• ショートカット（Shortcuts）：お使いのショートカットをメニューバーから実行。
• 次の会議（Next Meeting）：今後の予定を表示し、ビデオ会議にワンクリックで参加。予定は月表示のカレンダーにも表示されます。

ディスプレイツール（Pro）
• XDR輝度ブースト：Liquid Retina XDRディスプレイ搭載のMacBook Pro（14インチ・16インチ）またはPro Display XDRで、macOSが通常のコンテンツに設けている輝度の上限を超えて画面を明るくします。色はキャリブレーションどおりに保たれ、ディスプレイが熱を持つと自動で抑えます。メニュー、キーボードショートカット、ショートカットApp、Spotlight、Siriから切り替えられます。
• 暖色（Warmth）：白を暖かみのある色に。終日または夜間のみ。すべてのMacで使えます。

対応するMac
輝度ブースト以外のツールは、macOS 15.6以降のすべてのMacで使えます（メニューバーアイコンを隠す機能はmacOS 26以前のみ）。輝度ブーストには、HDRの余裕（ヘッドルーム）があるディスプレイが必要です。MacBook Air、iMac、一般的な外部ディスプレイにはありません。購入前に、無料体験でお使いのMacで動作するかをご確認ください。

プライバシーとアクセス許可
アカウント登録は不要です。アクセス許可は、それが必要なツールを初めて使うときにだけ求めます。スクリーンショットと画面上の文字・コードの読み取りには「画面収録」、次の会議には「カレンダー」、Bluetoothには「Bluetooth」、App Volumeには「システムオーディオ録音」。App Volumeはアプリの音をリアルタイムで中継するだけで、録音はしません。ファイルシェルフが開くのは、ドロップしたファイルだけです。これらのツールが読み取った内容がMacの外に送られることはありません。クリップボードの履歴はオンにするまで記録されず、パスワード管理アプリの項目は記録しません。

料金
ダウンロードは無料です。14種類の無料ツールは、ずっと無料で使えます。MaxCandela Proは初めてダウンロードした日から14日間無料で、その後は買い切りのMaxCandela Pro Lifetime、または月額サブスクリプションのMaxCandela Pro Monthlyをお選びいただけます。月額サブスクリプションは、App Storeのアカウント設定で解約するまで毎月自動更新されます。1回の購入で、同じApple AccountでサインインしているすべてのMacで使えます。

アプリのメニューと画面は英語のみです。

利用規約（EULA）：https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
プライバシーポリシー：https://maxcandela.com/privacy/
```

### What's New in This Version

```
MaxCandelaは、メニューバーのツールボックスになりました。おなじみの太陽アイコンに27種類のMacツール、そのうち14種類は無料です。輝度ブーストもこれまでどおり使えます。

• 無料ツール：スリープ防止、タイマー、Focus（作業と休憩のサイクル）、休憩リマインダー、短い履歴付きのクリップボードツール、スクラッチパッド、カラーピッカー、ジェネレーター（UUID、パスワード、タイムスタンプ、QRコード）、世界時計、月表示のカレンダー、サウンド、システム情報、デスクトップ（デスクトップのアイコンやノッチを隠す）、Extra Dim。
• Proツール：注釈付きスクリーンショット、画面上の文字のコピーとQRコードの読み取り、クリップボードマネージャー、画像変換とPDF結合ができるファイルシェルフ、アプリごとの音量、Bluetoothのワンクリック接続、背景のウインドウを暗くする機能、ショートカット、次の会議（予定は月表示のカレンダーにも表示）、メニューバーアイコンを隠す機能（macOS 26以前）、暖色（Warmth）、XDR輝度ブースト。
• ショートカットのアクション：ショートカットApp、Spotlight、Siriから、輝度ブーストのオン・オフ・切り替えができます。Raycast、Alfredなどのランチャーからは、maxcandela://boost/on・/off・/toggle のリンクで操作できます。
• Options：自分で決めるキーボードショートカット、バッテリー駆動時の一時停止、選んだアプリでのみブースト、ブーストするディスプレイの選択、ログイン時に起動、ツールを5つの短いメニューにまとめるメニューレイアウト。
• Proを14日間無料でお試しいただけるようになりました。
• 以前のバージョンからお使いの場合、アイコンをクリックすると、これまでどおりブーストが切り替わります。メニューはダブルクリックまたは右クリックで開きます。この動作はOptionsで変更できます。
```

---

## German (de-DE)

Check: „Bildschirmaufnahme“ and „Systemaudioaufnahme“ (the permission names
in System Settings), „Apple Account“ (Apple's German pages keep the English),
and whether „screenshot“ earns its place in the keywords next to
„bildschirmfoto“.

### Subtitle

```
Menüleisten-Tools & XDR-Boost
```

### Keywords

```
bildschirmfoto,screenshot,zwischenablage,ruhezustand,pomodoro,ocr,bluetooth,lautstärke,helligkeit
```

### Promotional text

```
27 Mac-Tools unter einem Symbol in der Menüleiste, 14 davon kostenlos. Pro: Bildschirmfotos mit Markierungen, Zwischenablage-Manager, Lautstärke pro App und XDR-Boost.
```

### Description

```
MaxCandela bündelt 27 Mac-Tools unter einem Symbol in der Menüleiste. 14 davon sind dauerhaft kostenlos; Pro können Sie 14 Tage lang kostenlos testen.

KOSTENLOS
• Wach bleiben (Keep Awake) – kein Ruhezustand für 30 Minuten, einige Stunden oder bis Sie es ausschalten.
• Timer und Focus – Countdown oder Arbeits- und Pausenzyklen (25/5, 50/10, 90/20 Minuten) in der Menüleiste.
• Pausen (Breaks) – nach 20 bis 60 Minuten Bildschirmzeit die Erinnerung, 20 Sekunden in die Ferne zu schauen. Nimmt der App, in der Sie tippen, nie den Fokus.
• Zwischenablage-Tools (Clipboard) – Groß-/Kleinschreibung, Zeilen sortieren, URL, Base64, JSON, SHA-256 und mehr, dazu ein Verlauf mit 15 Einträgen.
• Notizzettel (Scratchpad), Farbwähler (Color Picker), Weltuhr (World Clock), Monatskalender (Calendar).
• Generator (Generate) – UUID, Passwort, Zeitstempel, QR-Code aus der Zwischenablage.
• Ton (Sound) – Audiogeräte wechseln, Mikrofon stummschalten. System – CPU, Speicher, Festplatte, Batterie, lokale IP-Adresse.
• Schreibtisch (Desktop) – Schreibtischsymbole oder die Notch ausblenden.
• Extra Dim – dunkler, als die Helligkeitstasten erlauben. Auf jedem Mac.

PRO
• Bildschirmfoto (Screenshot) – Bereich, Fenster oder ganzen Bildschirm aufnehmen und markieren: Pfeile, Rechtecke, Text, Textmarker, Verpixeln, Schwärzen, Zuschneiden.
• Text sowie QR- und Barcodes vom Bildschirm kopieren (Copy Text / Scan QR Code from Screen) – erkannt auf Ihrem Mac, ohne Upload.
• Zwischenablage-Manager – 200 Einträge, Suche, Anheften, auf Wunsch über das Beenden hinaus gesichert.
• Dateiablage (File Shelf) – Bilder in JPEG, PNG oder HEIC umwandeln, verkleinern, Ortsangaben entfernen, PDFs zusammenführen. Wo neue Dateien gesichert werden, wählen Sie jedes Mal selbst.
• Lautstärke pro App (App Volume, 0–200 %), Bluetooth-Geräte mit einem Klick verbinden, Hintergrundfenster abdunkeln (Dim Background Windows).
• Symbole in der Menüleiste ausblenden (Hide Menu Bar Icons, bis macOS 26), Kurzbefehle (Shortcuts) starten, Nächstes Meeting (Next Meeting) – Videoanrufen mit einem Klick beitreten.
• XDR-Helligkeitsboost – auf einem MacBook Pro 14″ oder 16″ mit Liquid Retina XDR Display oder einem Pro Display XDR heller, als macOS es für normale Inhalte zulässt. Farbtreu; wird das Display warm, regelt er zurück. Schaltbar über das Menü, einen Tastaturkurzbefehl, die Kurzbefehle-App, Spotlight oder Siri.
• Wärme (Warmth) – ein wärmeres Weiß, den ganzen Tag oder nur nachts. Auf jedem Mac.

UNTERSTÜTZTE MACS
Jeder Mac mit macOS 15.6 oder neuer („Symbole in der Menüleiste ausblenden“ nur bis macOS 26). Der Boost braucht ein Display mit HDR-Reserve – MacBook Air, iMac und gewöhnliche externe Monitore haben keine. Prüfen Sie im kostenlosen Testzeitraum, ob er auf Ihrem Mac funktioniert, bevor Sie kaufen.

DATENSCHUTZ UND BERECHTIGUNGEN
Kein Account nötig. Berechtigungen werden erst bei der ersten Nutzung des jeweiligen Tools angefragt: Bildschirmaufnahme (Bildschirmfoto, Text und Codes), Kalender (Nächstes Meeting), Bluetooth, Systemaudioaufnahme (Lautstärke pro App – der Ton wird live durchgeleitet, nie aufgezeichnet). Nichts, was diese Tools lesen, verlässt Ihren Mac. Der Zwischenablage-Verlauf ist aus, bis Sie ihn einschalten, und überspringt Einträge aus Passwort-Managern.

PREISE
Kostenloser Download; die 14 kostenlosen Tools bleiben kostenlos. MaxCandela Pro ist ab dem ersten Download 14 Tage kostenlos, danach als Einmalkauf (MaxCandela Pro Lifetime) oder Monatsabo (MaxCandela Pro Monthly). Das Abo verlängert sich jeden Monat automatisch, bis Sie es in Ihren Account-Einstellungen im App Store kündigen. Ein Kauf gilt für alle Macs, die mit Ihrem Apple Account angemeldet sind.

Die App selbst ist nur auf Englisch verfügbar.

Nutzungsbedingungen (EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Datenschutzerklärung: https://maxcandela.com/privacy/
```

### What's New in This Version

```
MaxCandela ist jetzt ein Werkzeugkasten für die Menüleiste: 27 Mac-Tools unter demselben Sonnensymbol, 14 davon kostenlos. Der Helligkeitsboost ist weiterhin dabei.

• Kostenlos: Wach bleiben, Timer, Focus (Arbeits- und Pausenzyklen), Pausen-Erinnerungen, Zwischenablage-Tools mit kurzem Verlauf, Notizzettel, Farbwähler, Generator (UUIDs, Passwörter, Zeitstempel und QR-Codes), Weltuhr, Monatskalender, Ton, Systeminfos, Schreibtisch (Schreibtischsymbole oder Notch ausblenden) und Extra Dim.
• Pro: Bildschirmfoto mit Markierungs-Editor, Text und QR-Codes vom Bildschirm, Zwischenablage-Manager, Dateiablage mit Bildumwandlung und PDF-Zusammenführung, Lautstärke pro App, Bluetooth mit einem Klick, Hintergrundfenster abdunkeln, Kurzbefehle, Nächstes Meeting mit Ihren Terminen im Monatskalender, Symbole in der Menüleiste ausblenden (bis macOS 26), Wärme (Warmth) und der XDR-Helligkeitsboost.
• Kurzbefehle-Aktionen: den Boost über die Kurzbefehle-App, Spotlight oder Siri ein-, aus- oder umschalten – oder aus Raycast, Alfred und anderen Launchern mit den Links maxcandela://boost/on, /off und /toggle.
• Im Menü „Options“: eigener Tastaturkurzbefehl, Boost im Akkubetrieb pausieren, Boost nur in ausgewählten Apps, Auswahl des Displays, Start bei der Anmeldung und ein Menü-Layout, das die Tools in fünf kurze Menüs gruppiert.
• Pro lässt sich jetzt 14 Tage kostenlos testen.
• Wenn Sie MaxCandela schon vorher genutzt haben, schaltet ein Klick auf das Symbol weiterhin den Boost; Doppelklick oder Rechtsklick öffnet das Menü. Das lässt sich unter „Options“ ändern.
```

---

## French (fr-FR)

Check: « Enregistrement de l’écran » and « Enregistrement de l’audio du
système » (permission names in Réglages Système), « Compte Apple » (capital
C?), the new subtitle « Boîte à outils et boost XDR » (it replaced « Outils de
menu », so « menus » moved into the keywords), and whether to add non-breaking
spaces before « : » and « ; » — left as plain spaces here.

### Subtitle

```
Boîte à outils et boost XDR
```

### Keywords

```
capture,écran,presse-papiers,veille,pomodoro,ocr,bluetooth,volume,luminosité,hdr,assombrir,menus
```

### Promotional text

```
27 outils Mac sous une icône de la barre des menus, dont 14 gratuits. Pro ajoute captures d’écran annotées, gestionnaire de presse-papiers, volume par app et boost XDR.
```

### Description

```
MaxCandela réunit 27 outils pour Mac sous une seule icône de la barre des menus, dont 14 gratuits et sans limite de durée. Pro s’essaie gratuitement pendant 14 jours.

GRATUITS
• Rester éveillé (Keep Awake) — pas de mise en veille pendant 30 minutes, quelques heures ou jusqu’à ce que vous le désactiviez.
• Minuteur (Timer) et Focus — compte à rebours ou cycles travail/pause (25/5, 50/10, 90/20 minutes) dans la barre des menus.
• Pauses (Breaks) — toutes les 20 à 60 minutes d’écran, un rappel de regarder au loin 20 secondes, sans interrompre votre saisie.
• Outils de presse-papiers (Clipboard) — majuscules/minuscules, tri des lignes, URL, Base64, JSON, SHA-256 et plus, avec un historique de 15 éléments.
• Bloc-notes (Scratchpad), pipette (Color Picker), horloge universelle (World Clock), calendrier du mois (Calendar).
• Générateur (Generate) — UUID, mot de passe, horodatage, code QR de ce que vous avez copié.
• Son (Sound) — changer de périphérique audio, couper le micro. Système (System) — processeur, mémoire, disque, batterie, IP locale.
• Bureau (Desktop) — masquer les icônes du bureau ou l’encoche.
• Extra Dim — plus sombre que ne le permettent les touches de luminosité. Sur tous les Mac.

PRO
• Capture d’écran (Screenshot) — une zone, une fenêtre ou tout l’écran, puis flèches, rectangles, texte, surligneur, pixellisation, masquage, recadrage.
• Texte, codes QR et codes-barres copiés depuis l’écran (Copy Text / Scan QR Code from Screen), reconnus sur votre Mac.
• Gestionnaire de presse-papiers — 200 éléments, recherche, épingles, sauvegarde facultative.
• Étagère à fichiers (File Shelf) — conversion d’images en JPEG, PNG ou HEIC, redimensionnement, suppression de la localisation, fusion de PDF. Vous choisissez à chaque fois où enregistrer.
• Volume par app (App Volume, 0–200 %), Bluetooth en un clic, assombrissement des fenêtres d’arrière-plan (Dim Background Windows).
• Masquer des icônes de la barre des menus (Hide Menu Bar Icons, jusqu’à macOS 26), Raccourcis (Shortcuts), Prochaine réunion (Next Meeting) avec les appels vidéo rejoints en un clic.
• Boost de luminosité XDR — sur un MacBook Pro 14 ou 16 pouces à écran Liquid Retina XDR, ou un Pro Display XDR, il dépasse la luminosité que macOS impose aux contenus ordinaires. Couleurs fidèles ; il se modère quand l’écran chauffe. Depuis le menu, un raccourci clavier, l’app Raccourcis, Spotlight ou Siri.
• Chaleur (Warmth) — un blanc plus chaud, toute la journée ou seulement la nuit. Sur tous les Mac.

MAC COMPATIBLES
Tout Mac sous macOS 15.6 ou ultérieur (« Masquer des icônes de la barre des menus » : jusqu’à macOS 26). Le boost exige un écran disposant d’une marge HDR : MacBook Air, iMac et écrans externes ordinaires n’en ont pas. Vérifiez pendant l’essai qu’il fonctionne sur votre Mac avant d’acheter.

CONFIDENTIALITÉ
Aucun compte. Chaque autorisation n’est demandée qu’à la première utilisation de l’outil concerné : Enregistrement de l’écran (capture, texte et codes), Calendriers (Prochaine réunion), Bluetooth, Enregistrement de l’audio du système (Volume par app : le son est relayé en direct, jamais enregistré). Rien de ce que lisent ces outils ne quitte votre Mac. L’historique du presse-papiers est désactivé par défaut et ignore les éléments des gestionnaires de mots de passe.

TARIFS
Téléchargement gratuit ; les 14 outils gratuits le restent. MaxCandela Pro est gratuit pendant 14 jours à compter de votre premier téléchargement, puis en achat unique (MaxCandela Pro Lifetime) ou en abonnement mensuel (MaxCandela Pro Monthly), renouvelé automatiquement chaque mois jusqu’à sa résiliation dans les réglages de votre compte App Store. Un achat couvre tous les Mac connectés à votre Compte Apple.

L’app elle-même est uniquement en anglais.

Conditions d’utilisation (EULA) : https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Confidentialité : https://maxcandela.com/privacy/
```

### What's New in This Version

```
MaxCandela devient une boîte à outils pour la barre des menus : 27 outils Mac sous la même icône de soleil, dont 14 gratuits. Le boost de luminosité est toujours là.

• Gratuits : Rester éveillé, minuteur, Focus (cycles de travail et de pause), rappels de pause, outils de presse-papiers avec un court historique, bloc-notes, pipette, générateur (UUID, mots de passe, horodatages et codes QR), horloge universelle, calendrier du mois, son, infos système, Bureau (masquer les icônes du bureau ou l’encoche) et Extra Dim.
• Pro : capture d’écran avec éditeur d’annotations, copie du texte et lecture des codes QR à l’écran, gestionnaire de presse-papiers, étagère à fichiers avec conversion d’images et fusion de PDF, volume par app, Bluetooth en un clic, assombrissement des fenêtres d’arrière-plan, Raccourcis, Prochaine réunion avec vos événements dans le calendrier du mois, masquage des icônes de la barre des menus (jusqu’à macOS 26), Chaleur (Warmth) et le boost XDR.
• Actions Raccourcis : activez, coupez ou basculez le boost depuis l’app Raccourcis, Spotlight ou Siri — ou depuis Raycast, Alfred et d’autres lanceurs avec les liens maxcandela://boost/on, /off et /toggle.
• Menu Options : votre propre raccourci clavier, pause du boost sur batterie, boost uniquement dans les apps choisies, choix de l’écran, ouverture à la connexion, et une disposition du menu (Menu Layout) qui regroupe les outils en cinq menus courts.
• Pro s’essaie désormais gratuitement pendant 14 jours.
• Si vous utilisiez déjà MaxCandela, un clic sur l’icône active ou coupe toujours le boost ; un double-clic ou un clic droit ouvre le menu. Modifiable dans Options.
```

---

## Korean (ko)

Check: 화면 기록 and 시스템 오디오 녹음 (permission names in 시스템 설정),
데스크탑 vs 데스크톱 (Apple Korea writes 데스크탑 in "데스크탑 및 Dock"), and
the keywords 캡처 / 블루라이트 / 메뉴바.

### Subtitle

```
메뉴 막대 도구와 XDR 밝기 부스트
```

### Keywords

```
스크린샷,캡처,클립보드,기록,잠자기방지,뽀모도로,텍스트인식,OCR,QR코드,블루투스,음량,캘린더,컬러피커,타이머,화면밝기,HDR,어둡게,세계시계,블루라이트,메뉴바
```

### Promotional text

```
Mac 도구 27가지를 메뉴 막대 아이콘 하나에 담았습니다. 그중 14가지는 무료입니다. Pro에서는 마크업 스크린샷, 클립보드 관리자, 앱별 음량 조절, XDR 밝기 부스트를 사용할 수 있습니다.
```

### Description

```
MaxCandela는 Mac 도구 27가지를 메뉴 막대 아이콘 하나에 모았습니다. 그중 14가지는 기간 제한 없이 무료이며, Pro는 14일 동안 무료로 체험할 수 있습니다.

무료 도구
• 잠자기 방지(Keep Awake) — 30분, 몇 시간 또는 직접 끌 때까지 화면이 꺼지지 않게 합니다.
• 타이머(Timer)와 Focus — 카운트다운 또는 25/5·50/10·90/20분 작업·휴식 주기. 남은 시간이 메뉴 막대에 표시됩니다.
• 휴식 알림(Breaks) — 화면을 20~60분 사용할 때마다 20초 동안 먼 곳을 보라고 알려 줍니다. 입력 중인 앱의 포커스를 빼앗지 않습니다.
• 클립보드 도구(Clipboard) — 대소문자 변환, 줄 정렬, URL·Base64, JSON 정리, SHA-256 등. 최근 15개 항목의 기록도 제공합니다.
• 메모장(Scratchpad) — 입력하는 즉시 저장되는 떠 있는 메모 창.
• 컬러 피커(Color Picker), 생성기(Generate: UUID·비밀번호·타임스탬프·복사한 내용의 QR 코드), 세계 시계(World Clock), 월간 캘린더(Calendar).
• 사운드(Sound) — 오디오 기기 전환과 마이크 음소거. 시스템 정보(System) — CPU, 메모리, 디스크, 배터리, 가동 시간, 로컬 IP.
• 데스크탑(Desktop) — 데스크탑 아이콘을 숨기거나, 노치를 메뉴 막대의 검은 띠 뒤로 감춥니다.
• Extra Dim — 밝기 키의 최저 단계보다 더 어둡게. 모든 Mac에서 작동합니다.

Pro 도구
• 스크린샷(Screenshot) — 영역·창·전체 화면을 캡처하고 화살표, 사각형, 텍스트, 형광펜, 모자이크, 검게 가리기, 자르기로 마크업한 뒤 복사하거나 저장합니다.
• 화면 속 텍스트 복사(Copy Text from Screen)와 QR 코드·바코드 읽기(Scan QR Code from Screen). Mac에서 인식하며 업로드하지 않습니다.
• 클립보드 관리자 — 200개 항목, 검색, 고정, 종료 후에도 보관(선택 사항).
• 파일 선반(File Shelf) — 파일을 떠 있는 선반에 잠시 올려 두세요. 이미지를 JPEG·PNG·HEIC로 변환하고, 크기를 조절하고, 위치 정보를 지우고, PDF를 합칠 수 있습니다. 새 파일을 저장할 위치는 매번 직접 고릅니다.
• 앱별 음량(App Volume) — 앱마다 음소거부터 200%까지.
• Bluetooth — 페어링된 기기를 클릭 한 번으로 연결하거나 연결 해제합니다.
• 배경 창 어둡게 하기(Dim Background Windows) — 맨 앞 앱을 제외한 모든 창을 어둡게 합니다.
• 메뉴 막대 아이콘 숨기기(Hide Menu Bar Icons) — macOS 26 이하.
• 단축어(Shortcuts) — 내 단축어를 메뉴 막대에서 실행합니다.
• 다음 회의(Next Meeting) — 다가오는 일정을 보여 주고, 화상 회의에 클릭 한 번으로 참여합니다. 일정은 월간 캘린더에도 표시됩니다.

디스플레이 도구(Pro)
• XDR 밝기 부스트 — Liquid Retina XDR 디스플레이를 갖춘 14형·16형 MacBook Pro 또는 Pro Display XDR에서, macOS가 일상적인 콘텐츠에 걸어 두는 밝기 한도 이상으로 화면을 밝힙니다. 색 보정은 그대로 유지되며, 디스플레이가 뜨거워지면 스스로 밝기를 낮춥니다. 메뉴, 키보드 단축키, 단축어 앱, Spotlight, Siri로 켜고 끌 수 있습니다.
• 따뜻한 색(Warmth) — 하루 종일 또는 밤에만 더 따뜻한 흰색으로. 모든 Mac에서 작동합니다.

지원 Mac
밝기 부스트를 제외한 모든 도구는 macOS 15.6 이상의 모든 Mac에서 작동합니다(메뉴 막대 아이콘 숨기기는 macOS 26 이하에서만). 밝기 부스트에는 HDR 여유(헤드룸)가 있는 디스플레이가 필요하며, MacBook Air, iMac, 일반 외장 모니터에는 없습니다. 구매 전에 무료 체험 기간 동안 내 Mac에서 작동하는지 확인해 주세요.

개인정보 보호 및 권한
계정이 필요 없습니다. 권한은 해당 도구를 처음 사용할 때만 요청합니다. 스크린샷과 화면 속 텍스트·코드 읽기에는 화면 기록, 다음 회의에는 캘린더, Bluetooth에는 Bluetooth, App Volume에는 시스템 오디오 녹음 권한이 필요합니다. App Volume은 앱의 소리를 MaxCandela를 거쳐 실시간으로 내보낼 뿐 녹음하지 않습니다. 파일 선반은 직접 끌어다 놓은 파일만 엽니다. 이 도구들이 읽은 내용은 Mac 밖으로 나가지 않습니다. 클립보드 기록은 직접 켜기 전까지 꺼져 있으며, 암호 관리자의 항목은 건너뜁니다.

가격
무료로 다운로드할 수 있으며, 14가지 무료 도구는 계속 무료입니다. MaxCandela Pro는 처음 다운로드한 날부터 14일간 무료로 체험할 수 있고, 이후 일회성 구매(MaxCandela Pro Lifetime) 또는 월간 구독(MaxCandela Pro Monthly)을 선택할 수 있습니다. 구독은 App Store 계정 설정에서 해지할 때까지 매월 자동 갱신됩니다. 한 번 구매하면 같은 Apple 계정으로 로그인한 모든 Mac에서 사용할 수 있습니다.

앱은 영어로만 제공됩니다.

이용 약관(EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
개인정보 처리방침: https://maxcandela.com/privacy/
```

### What's New in This Version

```
MaxCandela가 메뉴 막대 도구 모음이 되었습니다. 익숙한 태양 아이콘 하나에 Mac 도구 27가지, 그중 14가지는 무료입니다. 밝기 부스트도 그대로 있습니다.

• 무료: 잠자기 방지, 타이머, Focus(작업·휴식 주기), 휴식 알림, 짧은 기록이 있는 클립보드 도구, 메모장, 컬러 피커, 생성기(UUID·비밀번호·타임스탬프·QR 코드), 세계 시계, 월간 캘린더, 사운드, 시스템 정보, 데스크탑(데스크탑 아이콘·노치 숨기기), Extra Dim.
• Pro: 마크업 편집기가 있는 스크린샷, 화면 속 텍스트 복사와 QR 코드 읽기, 클립보드 관리자, 이미지 변환과 PDF 합치기를 지원하는 파일 선반, 앱별 음량, Bluetooth 원클릭 연결, 배경 창 어둡게 하기, 단축어, 일정을 월간 캘린더에도 보여 주는 다음 회의, 메뉴 막대 아이콘 숨기기(macOS 26 이하), 따뜻한 색(Warmth), XDR 밝기 부스트.
• 단축어 동작: 단축어 앱, Spotlight, Siri에서 부스트를 켜고 끄거나 전환할 수 있습니다. Raycast, Alfred 같은 런처에서는 maxcandela://boost/on, /off, /toggle 링크를 사용하세요.
• Options: 나만의 키보드 단축키, 배터리 사용 시 부스트 일시 정지, 선택한 앱에서만 부스트, 부스트할 디스플레이 선택, 로그인 시 실행, 도구를 짧은 메뉴 다섯 개로 묶는 메뉴 레이아웃.
• 이제 Pro를 14일 동안 무료로 체험할 수 있습니다.
• 이전 버전을 쓰셨다면 지금처럼 아이콘을 클릭해 부스트를 켜고 끌 수 있고, 메뉴는 더블 클릭이나 오른쪽 클릭으로 열립니다. Options에서 바꿀 수 있습니다.
```

---

## Simplified Chinese (zh-Hans)

Check: “录屏” and “系统录音” (permission names in 系统设置), 拷贝 vs 复制
(Apple writes 拷贝; most people search 复制), and the keywords 截屏 / 护眼.

### Subtitle

```
菜单栏工具箱与 XDR 亮度增强
```

### Keywords

```
截图,截屏,剪贴板,历史,防休眠,番茄钟,文字识别,OCR,二维码,蓝牙,音量,日历,取色器,计时器,屏幕亮度,HDR,调暗,护眼,色温,世界时钟,密码生成
```

### Promotional text

```
27 款 Mac 工具集中在菜单栏的一个图标里，其中 14 款免费。Pro 版提供带标注的截图、剪贴板管理器、按 App 调节音量和 XDR 亮度增强。
```

### Description

```
MaxCandela 把 27 款 Mac 工具放进菜单栏的一个图标里，其中 14 款永久免费，Pro 可免费试用 14 天。

免费工具
• 防休眠（Keep Awake）—— 让屏幕保持唤醒 30 分钟、几个小时，或直到你手动关闭。
• 计时器（Timer）与 Focus —— 倒计时，或 25/5、50/10、90/20 分钟的工作与休息循环，剩余时间显示在菜单栏。
• 休息提醒（Breaks）—— 每使用屏幕 20 到 60 分钟，提醒你远眺 20 秒，不会打断你正在输入的 App。
• 剪贴板工具（Clipboard）—— 大小写转换、按行排序、URL 与 Base64、JSON 格式化、SHA-256 等，另有 15 条历史记录。
• 便笺（Scratchpad）—— 浮动的笔记窗口，边输入边保存。
• 取色器（Color Picker）、生成器（Generate：UUID、密码、时间戳、所拷贝内容的二维码）、世界时钟（World Clock）、月历（Calendar）。
• 声音（Sound）—— 切换音频设备、将麦克风静音。系统（System）—— CPU、内存、磁盘、电池、运行时间和本地 IP。
• 桌面（Desktop）—— 隐藏桌面图标，或用菜单栏上的一条黑色背景把刘海藏起来。
• Extra Dim —— 比亮度键的最低档更暗，所有 Mac 均可使用。

Pro 工具
• 截图（Screenshot）—— 截取区域、窗口或整个屏幕，再用箭头、矩形、文字、荧光笔、马赛克、涂黑和裁剪进行标注，然后拷贝或存储。
• 拷贝屏幕上的文字（Copy Text from Screen），识别屏幕上的二维码和条形码（Scan QR Code from Screen）。在 Mac 本地识别，不上传。
• 剪贴板管理器 —— 200 条记录、搜索、置顶，可选择在退出后保留。
• 文件架（File Shelf）—— 把文件暂放在浮动的文件架上。可将图片转换为 JPEG、PNG 或 HEIC，调整尺寸，移除位置信息，合并 PDF。新文件存储到哪里，每次都由你选择。
• 按 App 调节音量（App Volume）—— 每个 App 的音量，从静音到 200%。
• 蓝牙（Bluetooth）—— 一键连接或断开已配对的设备。
• 调暗后台窗口（Dim Background Windows）—— 调暗最前端 App 以外的所有窗口。
• 隐藏菜单栏图标（Hide Menu Bar Icons）—— 支持 macOS 26 及更早版本。
• 快捷指令（Shortcuts）—— 从菜单栏运行你的快捷指令。
• 下一个会议（Next Meeting）—— 显示即将开始的日程，一键加入视频通话；日程也会显示在月历中。

显示工具（同属 Pro）
• XDR 亮度增强 —— 在配备 Liquid Retina XDR 显示屏的 14 英寸或 16 英寸 MacBook Pro，或 Pro Display XDR 上，让日常内容突破 macOS 通常设定的亮度上限。色彩保持校准准确，显示屏变热时会自动回落。可通过菜单、键盘快捷键、“快捷指令”App、Spotlight 或 Siri 开关。
• 暖色（Warmth）—— 让白色更暖，可全天开启或仅在夜间开启。所有 Mac 均可使用。

适用的 Mac
除亮度增强外，所有工具均可在装有 macOS 15.6 或更高版本的任何 Mac 上使用（隐藏菜单栏图标仅支持 macOS 26 及更早版本）。亮度增强需要具备 HDR 余量的显示屏；MacBook Air、iMac 和普通外接显示器没有。购买前请在免费试用期内确认它在你的 Mac 上有效。

隐私与权限
无需注册账户。只有在首次使用需要权限的工具时才会请求：截图以及读取屏幕上的文字和二维码需要“录屏”权限，下一个会议需要“日历”权限，蓝牙需要“蓝牙”权限，App Volume 需要“系统录音”权限——它只是实时把 App 的声音经由 MaxCandela 播放出来，从不录制。文件架只会打开你拖入的文件。这些工具读取的内容不会离开你的 Mac。剪贴板历史在你开启之前保持关闭，并会跳过密码管理器中的项目。

价格
免费下载，14 款免费工具一直免费。MaxCandela Pro 自首次下载之日起可免费试用 14 天，之后可选择一次性买断（MaxCandela Pro Lifetime）或按月订阅（MaxCandela Pro Monthly）。订阅每月自动续订，直到你在 App Store 账户设置中取消。一次购买，即可用于登录同一 Apple 账户的所有 Mac。

App 界面仅提供英文。

使用条款（EULA）：https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
隐私政策：https://maxcandela.com/privacy/
```

### What's New in This Version

```
MaxCandela 现已成为菜单栏工具箱：同一个太阳图标里有 27 款 Mac 工具，其中 14 款免费。亮度增强功能依然保留。

• 免费工具：防休眠、计时器、Focus（工作与休息循环）、休息提醒、带简短历史记录的剪贴板工具、便笺、取色器、生成器（UUID、密码、时间戳和二维码）、世界时钟、月历、声音、系统信息、桌面（隐藏桌面图标或刘海）以及 Extra Dim。
• Pro 工具：带标注编辑器的截图、拷贝屏幕上的文字和识别二维码、剪贴板管理器、支持图片转换和 PDF 合并的文件架、按 App 调节音量、一键连接蓝牙、调暗后台窗口、快捷指令、在月历中显示日程的下一个会议、隐藏菜单栏图标（macOS 26 及更早版本）、暖色（Warmth）和 XDR 亮度增强。
• 快捷指令操作：可在“快捷指令”App、Spotlight 或 Siri 中打开、关闭或切换亮度增强；在 Raycast、Alfred 等启动器中，可使用 maxcandela://boost/on、/off 和 /toggle 链接。
• Options：自定义键盘快捷键、使用电池时暂停增强、仅在所选 App 中增强、选择要增强的显示器、登录时启动，以及把工具归入五个简短菜单的菜单布局。
• Pro 现可免费试用 14 天。
• 如果你之前用过 MaxCandela，点按图标仍会开关亮度增强；连按两次或右键点按会打开菜单。可在 Options 中更改。
```

---

## Spanish (Mexico) (es-MX)

Check: "Grabación de pantalla" and "Grabación de audio del sistema"
(permission names in Configuración del Sistema), "ícono" (accented, the usual
spelling in Mexico) and "Cuenta de Apple", "administrador" for *manager*
(Mexico) rather than "gestor" (Spain), and "la MacBook Pro / las Mac" (feminine,
as Apple Latin America writes it).

### Subtitle

```
Herramientas y brillo XDR
```

### Keywords

```
captura,pantalla,portapapeles,despierto,pomodoro,ocr,bluetooth,volumen,calendario,hdr,atenuar,menús
```

### Promotional text

```
27 herramientas para Mac en un solo ícono de la barra de menús, 14 gratis. Pro agrega capturas con anotaciones, historial del portapapeles, volumen por app y brillo XDR.
```

### Description

```
MaxCandela reúne 27 herramientas para Mac en un solo ícono de la barra de menús, 14 de ellas gratis y sin límite de tiempo. Pro se puede probar gratis durante 14 días.

GRATIS
• Mantener despierto (Keep Awake) — la pantalla no entra en reposo durante 30 minutos, unas horas o hasta que lo desactives.
• Temporizador (Timer) y Focus — cuenta regresiva o ciclos de trabajo y descanso (25/5, 50/10, 90/20 minutos) en la barra de menús.
• Descansos (Breaks) — cada 20 a 60 minutos frente a la pantalla, un aviso para mirar a lo lejos durante 20 segundos, sin interrumpir lo que escribes.
• Herramientas del portapapeles (Clipboard) — mayúsculas y minúsculas, ordenar líneas, URL, Base64, JSON, SHA-256 y más, con un historial de 15 elementos.
• Bloc de notas (Scratchpad), selector de color (Color Picker), reloj mundial (World Clock), calendario del mes (Calendar).
• Generador (Generate) — UUID, contraseña, marca de tiempo, código QR de lo que copiaste.
• Sonido (Sound) — cambia de dispositivo de audio y silencia el micrófono. Sistema (System) — CPU, memoria, disco, batería, IP local.
• Escritorio (Desktop) — oculta los íconos del escritorio o el notch.
• Extra Dim — más oscuro de lo que permiten las teclas de brillo. En cualquier Mac.

PRO
• Captura de pantalla (Screenshot) — una zona, una ventana o toda la pantalla, con flechas, rectángulos, texto, resaltador, pixelado, bloques negros y recorte.
• Copia texto y lee códigos QR y de barras en pantalla (Copy Text / Scan QR Code from Screen); se reconocen en tu Mac.
• Administrador del portapapeles — 200 elementos, búsqueda, elementos fijados y guardado opcional.
• Estante de archivos (File Shelf) — convierte imágenes a JPEG, PNG o HEIC, cambia su tamaño, quita los datos de ubicación y combina PDF. Tú eliges cada vez dónde se guardan.
• Volumen por app (App Volume, 0–200 %), Bluetooth con un clic, atenuar ventanas en segundo plano (Dim Background Windows).
• Ocultar íconos de la barra de menús (Hide Menu Bar Icons, hasta macOS 26), Atajos (Shortcuts), Próxima reunión (Next Meeting) con acceso en un clic a las videollamadas.
• Aumento de brillo XDR — en una MacBook Pro de 14 o 16 pulgadas con pantalla Liquid Retina XDR, o en un Pro Display XDR, supera el límite de brillo que macOS impone al contenido cotidiano. Colores fieles; se modera solo cuando la pantalla se calienta. Desde el menú, un atajo de teclado, la app Atajos, Spotlight o Siri.
• Calidez (Warmth) — un blanco más cálido, todo el día o solo de noche. En cualquier Mac.

MAC COMPATIBLES
Cualquier Mac con macOS 15.6 o posterior ("Ocultar íconos de la barra de menús": hasta macOS 26). El aumento de brillo necesita una pantalla con margen HDR: las MacBook Air, las iMac y los monitores externos comunes no lo tienen. Verifica durante la prueba gratuita que funcione en tu Mac antes de comprar.

PRIVACIDAD Y PERMISOS
No necesitas cuenta. Cada permiso se solicita solo la primera vez que usas la herramienta que lo necesita: Grabación de pantalla (captura, texto y códigos), Calendarios (Próxima reunión), Bluetooth y Grabación de audio del sistema (Volumen por app: el sonido pasa en vivo y nunca se graba). Nada de lo que leen estas herramientas sale de tu Mac. El historial del portapapeles está desactivado hasta que lo actives y omite los administradores de contraseñas.

PRECIOS
Descarga gratuita; las 14 herramientas gratis lo seguirán siendo. MaxCandela Pro es gratis durante 14 días desde tu primera descarga; después, elige una compra única (MaxCandela Pro Lifetime) o una suscripción mensual (MaxCandela Pro Monthly), que se renueva automáticamente cada mes hasta que la canceles en la configuración de tu cuenta de App Store. Una compra sirve para todas las Mac con tu Cuenta de Apple.

La app solo está disponible en inglés.

Términos de uso (EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Política de privacidad: https://maxcandela.com/privacy/
```

### What's New in This Version

```
MaxCandela ahora es una caja de herramientas para la barra de menús: 27 herramientas para Mac bajo el mismo ícono de sol, 14 de ellas gratis. El aumento de brillo sigue ahí.

• Gratis: Mantener despierto, temporizador, Focus (ciclos de trabajo y descanso), recordatorios de descanso, herramientas del portapapeles con un historial corto, bloc de notas, selector de color, generador (UUID, contraseñas, marcas de tiempo y códigos QR), reloj mundial, calendario del mes, sonido, información del sistema, Escritorio (ocultar los íconos del escritorio o el notch) y Extra Dim.
• Pro: captura de pantalla con editor de anotaciones, copiar texto y leer códigos QR en pantalla, administrador del portapapeles, estante de archivos con conversión de imágenes y combinación de PDF, volumen por app, Bluetooth con un clic, atenuar ventanas en segundo plano, Atajos, Próxima reunión con tus eventos en el calendario del mes, ocultar íconos de la barra de menús (hasta macOS 26), Calidez (Warmth) y el aumento de brillo XDR.
• Acciones de Atajos: activa, desactiva o alterna el aumento desde la app Atajos, Spotlight o Siri, o desde Raycast, Alfred y otros lanzadores con los enlaces maxcandela://boost/on, /off y /toggle.
• Options: tu propio atajo de teclado, pausar el aumento con batería, aumento solo en las apps que elijas, elegir qué pantalla aumentar, abrir al iniciar sesión y un diseño de menú (Menu Layout) que agrupa las herramientas en cinco menús cortos.
• Ahora puedes probar Pro gratis durante 14 días.
• Si ya usabas MaxCandela, un clic en el ícono sigue activando o desactivando el aumento; doble clic o clic derecho abre el menú. Puedes cambiarlo en Options.
```
