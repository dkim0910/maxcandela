# App Store listing — localizations

Paste-ready metadata for six more App Store localizations. **Nothing here has
been submitted.** Drafted 2026-11-22 by Claude, not by native speakers;
revised 2026-12-13, also by Claude, to match the English 2.1.6 listing and to
read less like a translation; brought level with the English 2.1.10 listing on
2026-12-18 and with 2.1.12 on 2026-12-21 (the widgets, Claude plan limits, the
new What's New), again by Claude. Have each one read by someone fluent before it
goes in: each locale opens with a "Check" line naming the terms Claude was
least sure of. Wrong keywords waste the field, and a clumsy description costs
conversions in exactly the market it was meant to win.

Why: the listing is still English only (iTunes lookup, 2026-12-13:
`languageCodesISO2A: ["EN"]`). Every localization adds its own subtitle and
100-character keyword field, which are what App Store search indexes, and its
own description for the people who land there. BetterDisplay ships its app in
38 languages; this only localizes the *listing*.

Rules these follow:

- **They describe 2.1.12** (29 tools, 15 free, six widgets). 2.1.12 (32) went
  to review on 2026-12-20 with the English listing only, so they wait for the
  next version: App Store Connect adds a localization only to an editable
  one. **"What's New" follows the English 2.1.12 notes**, not the longer ones
  2.1.14 (34) was submitted with on 2026-12-23. Replace it when the
  English notes change.
- **True for every service named.** AI Usage shows usage, spend or a
  balance depending on the service (DeepSeek and Kimi: a balance only; the
  Gemini API: requests and output tokens, no money), so no locale promises
  "usage and spend" for all of them.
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
  no row of its own — it lives under Clipboard — so it gets none. AI Usage,
  Extra Dock and Extra Dim are not translated at all, and "What's New" names
  menu rows (Link an Account, Show Extra Dock, Keep in Dock, Search Tools…)
  exactly as the menus show them, checked against the code 2026-12-18. The
  widgets keep the names the widget gallery shows (Switches, Timer & Focus).
  The app has no localized strings of its own.
- **Focus keeps its English name** everywhere. Apple translates its own Focus
  modes as 集中モード, Fokus, Concentration, 집중 모드, 专注模式 and
  Concentración; a translated name for our work/break timer would read as
  Apple's feature.
- **Apple's own words.** Menu bar, Shortcuts, Screen Recording, Calendar,
  Bluetooth, Apple Account, Save and Copy use the names Apple uses in that
  language, so the listing matches what people see in System Settings.
- **Condensed, not line for line.** The English description is 3,998 of 4,000
  characters, and German, French and Spanish run longer than English (their
  descriptions are close to the limit, so count again after any edit). Each
  locale keeps every tool, the widgets, the "which Macs" caveats, a short
  privacy and permissions paragraph and the pricing terms, and drops the
  asides.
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
not), and the keywords スクショ / 暗く / ブルーライト. New 2026-12-18:
「2つ目のDock」, 「トークン」, 「ハンドル」 (the dock's grab handle) and
「リンクしたキー」. New 2026-12-21: 「ウィジェットを編集」 (the macOS menu item),
「通知センター」, 「ステータスライン」 (Claude Code's status line) and 「上限」.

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
29種類のMacツールを、メニューバーのアイコンひとつに。AI Usageを含む15種類は無料です。Proでは注釈付きスクリーンショット、2つ目のDock、アプリごとの音量調整、XDR輝度ブーストが使えます。
```

### Description

```
MaxCandelaは、29種類のMacツールをメニューバーのアイコンひとつにまとめたアプリです。ツールは名前を入力して検索でき、デスクトップ用のウィジェットもあります。そのうち15種類は無料で、期限なく使えます。Proは14日間無料でお試しいただけます。

無料ツール
• スリープ防止（Keep Awake）：30分、数時間、またはオフにするまで、ディスプレイをスリープさせません。
• タイマー（Timer）とFocus：カウントダウンのほか、25/5・50/10・90/20分の作業と休憩のサイクルにも対応。残り時間はメニューバーに表示されます。
• 休憩リマインダー（Breaks）：画面を20〜60分使うたびに、20秒間遠くを見るよう知らせます。入力中のアプリからフォーカスを奪いません。
• クリップボードツール（Clipboard）：大文字・小文字の変換、行の並べ替え、URL・Base64、JSONの整形、SHA-256など。15件までの履歴も使えます。
• スクラッチパッド（Scratchpad）：入力したそばから保存される、浮かぶメモ。
• カラーピッカー（Color Picker）、ジェネレーター（Generate：UUID、パスワード、タイムスタンプ、コピーした内容のQRコードなど）、世界時計（World Clock）、月表示のカレンダー（Calendar）。
• サウンド（Sound）：オーディオ機器の切り替えとマイクのミュート。システム情報（System）：CPU、メモリ、ディスク、バッテリー、稼働時間、ローカルIP。
• AI Usage：OpenAI、Claude、Gemini API、Ollama、OpenRouter、DeepSeek、Kimiについて、各サービスが提供する利用量、利用金額、または残高を表示します。このMacでClaude Codeが使ったトークン数と、Claudeのプランの5時間と週間の上限をどこまで使ったかもわかります。
• デスクトップ（Desktop）：デスクトップのアイコンを隠したり、ノッチをメニューバーの黒い帯に溶け込ませたりできます。
• Extra Dim：明るさキーの最小値よりもさらに暗くします。すべてのMacで使えます。

ウィジェット
デスクトップと通知センターに置けます。
• Switches：輝度ブースト、Keep Awake、Extra Dim、Extra Dockなどをオン・オフします。Proツールのスイッチを使うにはProが必要です。
• Timer & Focus：ウィジェットから開始、一時停止、停止ができます。
• AI Usage、System、World Clock：ひと目で確認できます。

Proツール
• スクリーンショット（Screenshot）：範囲・ウインドウ・画面全体を撮影し、矢印、四角形、テキスト、蛍光ペン、モザイク、黒塗り、切り抜きで注釈を付けて、コピーまたは保存できます。
• 画面上の文字のコピー（Copy Text from Screen）と、QRコード・バーコードの読み取り（Scan QR Code from Screen）。認識はMac上で行い、送信しません。
• クリップボードマネージャー：200件の履歴、検索、ピン留め、終了後も残す設定（オプション）。
• ファイルシェルフ（File Shelf）：ファイルを浮かぶシェルフに一時置き。画像のJPEG・PNG・HEICへの変換、リサイズ、位置情報の削除、PDFの結合ができます。新しいファイルの保存先は毎回ご自分で選べます。
• アプリごとの音量（App Volume）：消音から200%まで、アプリ単位で調整。
• Bluetooth：ペアリング済みのデバイスをワンクリックで接続・接続解除。
• 背景のウインドウを暗くする（Dim Background Windows）：最前面のアプリ以外のウインドウを暗くします。
• Extra Dock：アプリ、ファイル、フォルダ、Webサイトを置ける2つ目のDock。好きな画面に置くことも、画面の端に隠しておくこともできます。
• メニューバーアイコンを隠す（Hide Menu Bar Icons）：macOS 26以前。
• ショートカット（Shortcuts）：お使いのショートカットをメニューバーから実行。
• 次の会議（Next Meeting）：今後の予定を表示し、ビデオ会議にワンクリックで参加。予定は月表示のカレンダーにも表示されます。

ディスプレイツール（Pro）
• XDR輝度ブースト：Liquid Retina XDRディスプレイ搭載のMacBook Pro（14インチ・16インチ）またはPro Display XDRで、macOSが通常のコンテンツに設けている輝度の上限を超えて画面を明るくします。色はキャリブレーションどおりに保たれ、ディスプレイが熱を持つと自動で抑えます。メニュー、キーボードショートカット、ショートカットApp、Spotlight、Siriから切り替えられます。
• 暖色（Warmth）：白を暖かみのある色に。終日または夜間のみ。すべてのMacで使えます。

対応するMac
輝度ブースト以外のツールは、macOS 15.6以降のすべてのMacで使えます（メニューバーアイコンを隠す機能はmacOS 26以前のみ）。輝度ブーストには、HDRの余裕（ヘッドルーム）があるディスプレイが必要です。MacBook Air、iMac、一般的な外部ディスプレイにはありません。購入前に、無料体験でお使いのMacで動作するかをご確認ください。

プライバシーとアクセス許可
アカウント登録は不要です。アクセス許可は、それが必要なツールを初めて使うときにだけ求めます。スクリーンショットと画面上の文字・コードの読み取りには「画面収録」、次の会議には「カレンダー」、Bluetoothには「Bluetooth」、App Volumeには「システムオーディオ録音」。App Volumeはアプリの音をリアルタイムで中継するだけで、録音はしません。ファイルシェルフが開くのは、ドロップしたファイルだけです。これらのツールが読み取った内容がMacの外に送られることはありません。AI Usageは、リンクしたキーをそれぞれのサービスにだけ送信します。クリップボードの履歴はオンにするまで記録されず、パスワード管理アプリの項目は記録しません。

料金
ダウンロードは無料です。15種類の無料ツールとウィジェットは、ずっと無料で使えます。MaxCandela Proは初めてダウンロードした日から14日間無料で、その後は買い切りのMaxCandela Pro Lifetime、または月額サブスクリプションのMaxCandela Pro Monthlyをお選びいただけます。月額サブスクリプションは、App Storeのアカウント設定で解約するまで毎月自動更新されます。1回の購入で、同じApple AccountでサインインしているすべてのMacで使えます。

アプリのメニューと画面は英語のみです。

利用規約（EULA）：https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
プライバシーポリシー：https://maxcandela.com/privacy/
```

### What's New in This Version

```
新機能：ウィジェット（無料）
デスクトップと通知センターに置けるウィジェットが6種類加わりました。Controlキーを押しながらデスクトップをクリックし、「ウィジェットを編集」、MaxCandelaの順に選びます。手順は、メニューの上のほうにある Add Desktop Widgets でも確認できます。

• Switches：輝度ブースト、Keep Awake、Extra Dim、デスクトップアイコンを隠す機能、背景のウインドウを暗くする機能、Extra Dockをワンクリックでオン・オフします。アイコンだけの小さなウィジェットもあります。
• Timer & Focus：タイマーやFocusをウィジェットから開始し、一時停止、スキップ、停止できます。残り時間も表示されます。
• AI Usage：Claudeのプランの上限をリングで表示します。リンクしたほかのアカウントの利用量や残高も確認できます。
• System：CPU、メモリ、ディスクの空き容量、バッテリー。
• World Clock：選んだ都市の時刻。

Proツールのスイッチを使うには、メニューと同じくProが必要です。ボタン以外の部分をクリックすると、MaxCandelaのメニューが開きます。

新機能：AI Usage（無料）
お使いのAIサービスの利用量、利用金額、残高を、各サービスのダッシュボードを開かずに確認できます。対応しているのはOpenAI、Anthropic（Claude）、Gemini API、Ollama、OpenRouter、DeepSeek、Kimiで、表示される項目はサービスによって異なります。AI Usage > Link an Account を選び、そのサービスのキーを貼り付けてください。GeminiはGoogleでサインインします。Show in Menu Bar を選ぶと、数値がメニューバーのアイコンの横に表示されます。

Claude Codeをお使いの場合は、そのフォルダをリンクすると、このMacで使ったトークン数（直近1時間・5時間・7日間）が表示されます。Claude Pro、Max、Ultraプランでは、Claude Code > Show Plan Limits で、5時間と週間の上限をどこまで使ったか、いつリセットされるかも表示できます。これはClaude自身の数値です。Turn On を選ぶと、.claudeフォルダにあるClaude Codeのステータスラインに小さなスクリプトが追加され、Turn Off Plan Limits で取り除かれます。

キーはMacのキーチェーンに保存され、そのキーのサービスにだけ送信されます。開発元には何も送信されません。

新機能：Extra Dock（Pro）
選んだアプリ、フォルダ、ファイル、Webサイトを並べられる、2つ目のDockです。画面の好きな場所に置くことも、画面の端に隠しておき、ポインタを端に動かしたときだけ表示することもできます。Extra Dock > Show Extra Dock でオンにします。

• 追加：アプリ、フォルダ、ファイル、ブラウザのリンクをドロップするか、右クリックして Add App、Add Folder or File、Add Website を選びます。
• 削除と並べ替え：アイコンを右クリックして Remove from Dock を選ぶと削除、ドラッグすると並べ替えができます。
• 移動：ポインタを合わせると端に現れるハンドルをドラッグします。
• 隠す：右クリックして Hide Extra Dock を選びます。使い方は、同じメニューの How to Use the Extra Dock で確認できます。

新機能：Search Tools
ツールや設定を、名前を入力して探せます。Toolsの最初の行にある Search Tools を選び、数文字入力してReturnキーを押すと実行されます。

その他
• maxcandela:// のリンクやショートカットから輝度ブーストをオフにするとき、数秒遅れることがある問題を修正しました。
• VoiceOverなどの支援機能から、メニューバーのアイコンを押してメニューを開けるようになりました。
• App Volumeで、Google Chromeがヘルパープロセスの名前ではなく、Chrome自身の名前で表示されるようになりました。
• バグの修正と、内部的な改善を行いました。

バージョン1からアップデートされる方へ
MaxCandelaは、メニューバーのツールボックスになりました。おなじみの太陽アイコンに29種類のMacツール、そのうち15種類は無料です。輝度ブーストもこれまでどおり使え、アイコンをクリックすると切り替わります。メニューはダブルクリックまたは右クリックで開きます。この動作はOptionsで変更できます。
```

---

## German (de-DE)

Check: „Bildschirmaufnahme“ and „Systemaudioaufnahme“ (the permission names
in System Settings), „Apple Account“ (Apple's German pages keep the English),
and whether „screenshot“ earns its place in the keywords next to
„bildschirmfoto“. New 2026-12-18: „Schlüsselbund“ (Keychain), „Tokens“,
„Griff“ (the dock's grab handle) and
„Zeilenschalter“. New 2026-12-21: „Widgets bearbeiten“ (the macOS menu item),
„Mitteilungszentrale“, „Statuszeile“ (Claude Code's status line), „Limits“ and
„Bedienungshilfen“.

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
29 Mac-Tools unter einem Symbol in der Menüleiste, 15 davon kostenlos, auch AI Usage. Pro: Bildschirmfotos mit Markierungen, zweites Dock, Lautstärke pro App, XDR-Boost.
```

### Description

```
MaxCandela bündelt 29 Mac-Tools unter einem Symbol in der Menüleiste, per Texteingabe durchsuchbar, mit Widgets für den Schreibtisch. 15 sind dauerhaft kostenlos; Pro testen Sie 14 Tage gratis.

KOSTENLOS
• Wach bleiben (Keep Awake) – kein Ruhezustand, für eine feste Zeit oder bis zum Ausschalten.
• Timer und Focus – Countdown oder Arbeits- und Pausenzyklen (25/5, 50/10, 90/20 Minuten) in der Menüleiste.
• Pausen (Breaks) – erinnert nach 20 bis 60 Minuten am Bildschirm daran, 20 Sekunden in die Ferne zu schauen.
• Zwischenablage-Tools (Clipboard) – Groß-/Kleinschreibung, Zeilen sortieren, URL, Base64, JSON, SHA-256 und mehr, dazu ein Verlauf mit 15 Einträgen.
• Notizzettel (Scratchpad), Farbwähler (Color Picker), Weltuhr (World Clock), Monatskalender (Calendar).
• Generator (Generate) – UUID, Passwort, Zeitstempel, QR-Code aus der Zwischenablage.
• Ton (Sound) – Audiogeräte wechseln, Mikrofon stummschalten. System – CPU, Speicher, Festplatte, Batterie, lokale IP.
• AI Usage – Nutzung, Kosten oder Guthaben bei OpenAI, Claude, der Gemini API, Ollama, OpenRouter, DeepSeek und Kimi, dazu die Tokens von Claude Code und die 5-Stunden- und Wochenlimits Ihres Claude-Plans.
• Schreibtisch (Desktop) – Schreibtischsymbole oder die Notch ausblenden.
• Extra Dim – dunkler, als die Helligkeitstasten erlauben.

WIDGETS
Für Schreibtisch und Mitteilungszentrale:
• Switches – Boost, Keep Awake, Extra Dim, Extra Dock und mehr schalten. Schalter für Pro-Tools brauchen Pro.
• Timer & Focus – starten, pausieren, stoppen.
• AI Usage, System und World Clock auf einen Blick.

PRO
• Bildschirmfoto (Screenshot) – Bereich, Fenster oder Bildschirm aufnehmen und markieren: Pfeile, Text, Textmarker, Verpixeln, Schwärzen, Zuschneiden.
• Text sowie QR- und Barcodes vom Bildschirm kopieren (Copy Text / Scan QR Code from Screen) – erkannt auf Ihrem Mac.
• Zwischenablage-Manager – 200 Einträge, Suche, Anheften, auf Wunsch gesichert.
• Dateiablage (File Shelf) – Bilder in JPEG, PNG oder HEIC umwandeln, verkleinern, Ortsangaben entfernen, PDFs zusammenführen.
• Lautstärke pro App (App Volume, 0–200 %), Bluetooth mit einem Klick, Hintergrundfenster abdunkeln (Dim Background Windows).
• Extra Dock – ein zweites Dock für Apps, Dateien, Ordner und Websites.
• Symbole in der Menüleiste ausblenden (Hide Menu Bar Icons, bis macOS 26), Kurzbefehle (Shortcuts) starten, Nächstes Meeting (Next Meeting) – Videoanrufen mit einem Klick beitreten.
• XDR-Helligkeitsboost – auf einem MacBook Pro 14″ oder 16″ mit Liquid Retina XDR Display oder einem Pro Display XDR heller, als macOS es für normale Inhalte zulässt. Farbtreu; wird das Display warm, regelt er zurück.
• Wärme (Warmth) – ein wärmeres Weiß, den ganzen Tag oder nur nachts.

UNTERSTÜTZTE MACS
Soweit nicht anders angegeben, jeder Mac mit macOS 15.6 oder neuer. Der Boost braucht ein Display mit HDR-Reserve – MacBook Air, iMac und gewöhnliche externe Monitore haben keine. Prüfen Sie vor dem Kauf im Testzeitraum, ob er auf Ihrem Mac funktioniert.

DATENSCHUTZ UND BERECHTIGUNGEN
Kein Account nötig. Berechtigungen werden erst bei der ersten Nutzung eines Tools angefragt: Bildschirmaufnahme (Bildschirmfoto, Text und Codes), Kalender (Nächstes Meeting), Bluetooth, Systemaudioaufnahme (Lautstärke pro App – live, nie aufgezeichnet). Nichts, was diese Tools lesen, verlässt Ihren Mac. AI Usage sendet jeden Schlüssel nur an seinen Dienst.

PREISE
Kostenloser Download; die 15 kostenlosen Tools und die Widgets bleiben es. MaxCandela Pro ist ab dem ersten Download 14 Tage kostenlos, danach als Einmalkauf (MaxCandela Pro Lifetime) oder Monatsabo (MaxCandela Pro Monthly). Das Abo verlängert sich jeden Monat automatisch, bis Sie es in Ihren Account-Einstellungen im App Store kündigen. Ein Kauf gilt für alle Macs, die mit Ihrem Apple Account angemeldet sind.

Die App gibt es nur auf Englisch.

Nutzungsbedingungen (EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Datenschutzerklärung: https://maxcandela.com/privacy/
```

### What's New in This Version

```
NEU: WIDGETS (KOSTENLOS)
Sechs MaxCandela-Widgets für Schreibtisch und Mitteilungszentrale. Klicken Sie bei gedrückter Control-Taste auf den Schreibtisch und wählen Sie „Widgets bearbeiten“, dann MaxCandela. „Add Desktop Widgets“, weit oben im Menü, zeigt die Schritte.

• Switches: Helligkeitsboost, Keep Awake, Extra Dim, Schreibtischsymbole ausblenden, Hintergrundfenster abdunkeln und Extra Dock mit einem Klick schalten. Auch als kleines Widget nur mit Symbolen.
• Timer & Focus: im Widget starten, pausieren, überspringen oder stoppen.
• AI Usage: die Limits Ihres Claude-Plans als Ringe, dazu Verbrauch oder Guthaben Ihrer anderen verknüpften Accounts.
• System: CPU, Speicher, freier Speicherplatz und Batterie.
• World Clock: die Zeit in Ihren Städten.

Ein Schalter für ein Pro-Tool braucht Pro, wie im Menü. Ein Klick an anderer Stelle öffnet das MaxCandela-Menü.

NEU: AI USAGE (KOSTENLOS)
Sehen Sie Verbrauch, Kosten oder Guthaben bei Ihren KI-Diensten, ohne deren Dashboards zu öffnen: OpenAI, Anthropic (Claude), Gemini API, Ollama, OpenRouter, DeepSeek und Kimi. Wählen Sie AI Usage > Link an Account und fügen Sie einen Schlüssel des Dienstes ein; bei Gemini melden Sie sich mit Google an. „Show in Menu Bar“ zeigt einen Wert neben dem Symbol in der Menüleiste.

Wer Claude Code nutzt, verknüpft dessen Ordner und sieht die Tokens, die es auf diesem Mac in der letzten Stunde, den letzten fünf Stunden und sieben Tagen verbraucht hat. Mit Claude Pro, Max oder Ultra zeigt Claude Code > Show Plan Limits auch, wie viel vom 5-Stunden- und vom Wochenlimit verbraucht ist und wann beide zurückgesetzt werden. Das sind Claudes eigene Werte: „Turn On“ ergänzt ein kleines Skript in der Statuszeile von Claude Code im Ordner .claude, „Turn Off Plan Limits“ entfernt es wieder.

Ihre Schlüssel bleiben im Schlüsselbund Ihres Mac und gehen nur an den Dienst, zu dem sie gehören. An uns wird nichts gesendet.

NEU: EXTRA DOCK (PRO)
Ein zweites Dock für Apps, Ordner, Dateien und Websites Ihrer Wahl, irgendwo auf dem Bildschirm oder am Rand verborgen, bis Sie den Zeiger dorthin bewegen. Einschalten: Extra Dock > Show Extra Dock.

• Hinzufügen: App, Ordner, Datei oder Browser-Link darauf ziehen, oder per Rechtsklick „Add App“, „Add Folder or File“ oder „Add Website“ wählen.
• Entfernen oder ordnen: Rechtsklick auf ein Symbol und „Remove from Dock“, oder Symbole im Dock ziehen.
• Bewegen: auf das Dock zeigen und den Griff ziehen, der an seinem Ende erscheint.
• Ausblenden: Rechtsklick und „Hide Extra Dock“. Im selben Menü steht „How to Use the Extra Dock“.

NEU: SEARCH TOOLS
Finden Sie jedes Tool und jede Einstellung über den Namen: „Search Tools“ wählen, die erste Zeile unter „Tools“, ein paar Buchstaben tippen und den Zeilenschalter drücken.

AUSSERDEM
• Der Boost schaltet sich über maxcandela://-Links und Kurzbefehle ohne gelegentliche Verzögerung aus.
• VoiceOver und andere Bedienungshilfen können das Menü über das Symbol in der Menüleiste öffnen.
• App Volume zeigt Google Chrome unter seinem eigenen Namen.
• Fehlerbehebungen und Verbesserungen unter der Haube.

UPDATE VON VERSION 1?
MaxCandela ist jetzt ein Werkzeugkasten für die Menüleiste: 29 Mac-Tools unter demselben Sonnensymbol, 15 davon kostenlos. Ein Klick auf das Symbol schaltet weiterhin den Boost; Doppelklick oder Rechtsklick öffnet das Menü. Ändern lässt sich das unter „Options“.
```

---

## French (fr-FR)

Check: « Enregistrement de l’écran » and « Enregistrement de l’audio du
système » (permission names in Réglages Système), « Compte Apple » (capital
C?), the new subtitle « Boîte à outils et boost XDR » (it replaced « Outils de
menu », so « menus » moved into the keywords), and whether to add non-breaking
spaces before « : » and « ; » — left as plain spaces here. New 2026-12-18:
« tokens » (or « jetons »), « trousseau » (Keychain), « poignée » (the
dock's grab handle), « casse » for upper/lower case, and « comptes liés ».
New 2026-12-21: « Modifier les widgets » (the macOS menu item), « centre de
notifications », « forfait », « ligne d’état » (Claude Code's status line) and
« aides techniques ».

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
29 outils Mac sous une icône de la barre des menus, dont 15 gratuits, AI Usage compris. Pro ajoute captures d’écran annotées, second Dock, volume par app et boost XDR.
```

### Description

```
MaxCandela réunit 29 outils pour Mac sous une icône de la barre des menus, avec recherche par nom et widgets de bureau. 15 sont gratuits, sans limite de durée. Pro s’essaie gratuitement 14 jours.

GRATUITS
• Rester éveillé (Keep Awake) — pas de mise en veille pendant une durée choisie ou jusqu’à l’arrêt.
• Minuteur (Timer) et Focus — compte à rebours ou cycles travail/pause (25/5, 50/10, 90/20 min).
• Pauses (Breaks) — toutes les 20 à 60 minutes d’écran, un rappel de regarder au loin 20 secondes.
• Outils de presse-papiers (Clipboard) — casse, tri des lignes, URL, Base64, JSON, SHA-256 et plus, avec un historique de 15 éléments.
• Bloc-notes (Scratchpad), pipette (Color Picker), horloge universelle (World Clock), calendrier du mois (Calendar).
• Générateur (Generate) — UUID, mot de passe, horodatage, code QR du presse-papiers.
• Son (Sound) — changer de périphérique audio, couper le micro. Système (System) — processeur, mémoire, disque, batterie, IP locale.
• AI Usage — consommation, dépenses ou solde chez OpenAI, Claude, l’API Gemini, Ollama, OpenRouter, DeepSeek et Kimi, les tokens de Claude Code et les limites (5 heures et semaine) de votre forfait Claude.
• Bureau (Desktop) — masquer les icônes du bureau ou l’encoche.
• Extra Dim — plus sombre que ne le permettent les touches de luminosité.

WIDGETS
Pour le bureau et le centre de notifications :
• Switches — activer ou couper boost, Keep Awake, Extra Dim, Extra Dock et plus. Pro requis pour les outils Pro.
• Timer & Focus — lancer, suspendre, arrêter.
• AI Usage, System et World Clock en un coup d’œil.

PRO
• Capture d’écran (Screenshot) — zone, fenêtre ou écran entier, puis flèches, texte, surligneur, pixellisation, masquage, recadrage.
• Texte, codes QR et codes-barres copiés depuis l’écran (Copy Text / Scan QR Code from Screen), reconnus sur votre Mac.
• Gestionnaire de presse-papiers — 200 éléments, recherche, épingles, sauvegarde facultative.
• Étagère à fichiers (File Shelf) — images en JPEG, PNG ou HEIC, redimensionnement, retrait de la localisation, fusion de PDF.
• Volume par app (App Volume, 0–200 %), Bluetooth en un clic, fenêtres d’arrière-plan assombries (Dim Background Windows).
• Extra Dock — un second Dock pour apps, fichiers, dossiers et sites web.
• Masquer des icônes de la barre des menus (Hide Menu Bar Icons, jusqu’à macOS 26), Raccourcis (Shortcuts), Prochaine réunion (Next Meeting) et ses appels vidéo en un clic.
• Boost de luminosité XDR — sur un MacBook Pro 14 ou 16 pouces à écran Liquid Retina XDR, ou un Pro Display XDR, il dépasse la luminosité que macOS impose aux contenus ordinaires. Couleurs fidèles ; il se modère quand l’écran chauffe.
• Chaleur (Warmth) — un blanc plus chaud, toute la journée ou seulement la nuit.

MAC COMPATIBLES
Sauf mention contraire, tout Mac sous macOS 15.6 ou ultérieur. Le boost exige un écran avec une marge HDR : MacBook Air, iMac et écrans externes ordinaires n’en ont pas. Testez-le pendant l’essai, avant d’acheter.

CONFIDENTIALITÉ
Aucun compte. Les autorisations ne sont demandées qu’au premier usage de l’outil concerné : Enregistrement de l’écran (capture, texte et codes), Calendriers (Prochaine réunion), Bluetooth, Enregistrement de l’audio du système (Volume par app : en direct, jamais enregistré). Rien de ce que lisent ces outils ne quitte votre Mac. AI Usage n’envoie chaque clé qu’à son propre service.

TARIFS
Téléchargement gratuit ; les 15 outils gratuits et les widgets le restent. MaxCandela Pro est gratuit 14 jours à compter de votre premier téléchargement, puis en achat unique (MaxCandela Pro Lifetime) ou en abonnement mensuel (MaxCandela Pro Monthly), renouvelé automatiquement chaque mois jusqu’à sa résiliation dans les réglages de votre compte App Store. Un achat couvre tous les Mac connectés à votre Compte Apple.

L’app est uniquement en anglais.

Conditions d’utilisation (EULA) : https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Confidentialité : https://maxcandela.com/privacy/
```

### What's New in This Version

```
NOUVEAU : WIDGETS (GRATUITS)
Six widgets MaxCandela pour le bureau et le centre de notifications. Cliquez sur le bureau en maintenant la touche Contrôle enfoncée, choisissez « Modifier les widgets », puis MaxCandela. « Add Desktop Widgets », en haut du menu, montre les étapes.

• Switches : activez ou coupez d’un clic le boost, Keep Awake, Extra Dim, les icônes du bureau, l’assombrissement des fenêtres d’arrière-plan et l’Extra Dock. Aussi en petit widget, avec les icônes seules.
• Timer & Focus : lancez, mettez en pause, passez ou arrêtez depuis le widget.
• AI Usage : les limites de votre forfait Claude en anneaux, et la consommation ou le solde de vos autres comptes liés.
• System : processeur, mémoire, espace disque libre et batterie.
• World Clock : l’heure dans vos villes.

Un bouton d’outil Pro demande Pro, comme dans le menu. Un clic ailleurs sur un widget ouvre le menu de MaxCandela.

NOUVEAU : AI USAGE (GRATUIT)
Voyez votre consommation, vos dépenses ou votre solde chez vos services d’IA sans ouvrir leurs tableaux de bord : OpenAI, Anthropic (Claude), l’API Gemini, Ollama, OpenRouter, DeepSeek et Kimi. Choisissez AI Usage > Link an Account, puis collez une clé de ce service ; pour Gemini, connectez-vous avec Google. « Show in Menu Bar » affiche un chiffre à côté de l’icône de la barre des menus.

Avec Claude Code, liez son dossier pour voir les tokens consommés sur ce Mac sur les dernières 1 h, 5 h et 7 jours. Avec un forfait Claude Pro, Max ou Ultra, Claude Code > Show Plan Limits indique aussi la part utilisée de vos limites de 5 heures et de la semaine, et quand elles se réinitialisent. Ce sont les chiffres de Claude : « Turn On » ajoute un petit script à la ligne d’état de Claude Code, dans votre dossier .claude, et « Turn Off Plan Limits » le retire.

Vos clés restent dans le trousseau de votre Mac et ne sont envoyées qu’au service auquel elles appartiennent. Rien ne nous est transmis.

NOUVEAU : EXTRA DOCK (PRO)
Un second Dock pour les apps, dossiers, fichiers et sites web de votre choix, où vous voulez à l’écran ou masqué au bord jusqu’à ce que vous y ameniez le pointeur. Activez-le avec Extra Dock > Show Extra Dock.

• Ajouter : déposez-y une app, un dossier, un fichier ou un lien de navigateur, ou faites un clic droit et choisissez « Add App », « Add Folder or File » ou « Add Website ».
• Retirer ou réorganiser : clic droit sur une icône, puis « Remove from Dock », ou faites glisser les icônes.
• Déplacer : placez le pointeur sur le dock et faites glisser la poignée qui apparaît à son extrémité.
• Masquer : clic droit, puis « Hide Extra Dock ». « How to Use the Extra Dock » est dans le même menu.

NOUVEAU : SEARCH TOOLS
Trouvez un outil ou un réglage par son nom : choisissez « Search Tools », la première ligne sous Tools, tapez quelques lettres, puis appuyez sur Retour.

ET AUSSI
• Le boost se coupe sans délai occasionnel depuis un lien maxcandela:// ou un raccourci.
• VoiceOver et les autres aides techniques peuvent ouvrir le menu depuis l’icône.
• App Volume affiche Google Chrome sous son propre nom.
• Corrections de bugs et améliorations internes.

VOUS VENEZ DE LA VERSION 1 ?
MaxCandela devient une boîte à outils pour la barre des menus : 29 outils Mac sous la même icône de soleil, dont 15 gratuits. Un clic sur l’icône active ou coupe toujours le boost ; un double-clic ou un clic droit ouvre le menu. Modifiable dans Options.
```

---

## Korean (ko)

Check: 화면 기록 and 시스템 오디오 녹음 (permission names in 시스템 설정),
데스크탑 vs 데스크톱 (Apple Korea writes 데스크탑 in "데스크탑 및 Dock"), and
the keywords 캡처 / 블루라이트 / 메뉴바. New 2026-12-18: 키체인, 토큰,
핸들 (the dock's grab handle), and 오른쪽 클릭 vs 보조 클릭.
New 2026-12-21: 위젯 편집 (the macOS menu item), 알림 센터, 요금제, 상태 표시줄
(Claude Code's status line) and 손쉬운 사용.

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
Mac 도구 29가지를 메뉴 막대 아이콘 하나에 담았습니다. AI Usage를 포함한 15가지는 무료입니다. Pro에서는 마크업 스크린샷, 두 번째 Dock, 앱별 음량 조절, XDR 밝기 부스트를 사용할 수 있습니다.
```

### Description

```
MaxCandela는 Mac 도구 29가지를 메뉴 막대 아이콘 하나에 모았고, 이름을 입력해 원하는 도구를 바로 찾을 수 있습니다. 데스크탑용 위젯도 있습니다. 그중 15가지는 기간 제한 없이 무료이며, Pro는 14일 동안 무료로 체험할 수 있습니다.

무료 도구
• 잠자기 방지(Keep Awake) — 30분, 몇 시간 또는 직접 끌 때까지 화면이 꺼지지 않게 합니다.
• 타이머(Timer)와 Focus — 카운트다운 또는 25/5·50/10·90/20분 작업·휴식 주기. 남은 시간이 메뉴 막대에 표시됩니다.
• 휴식 알림(Breaks) — 화면을 20~60분 사용할 때마다 20초 동안 먼 곳을 보라고 알려 줍니다. 입력 중인 앱의 포커스를 빼앗지 않습니다.
• 클립보드 도구(Clipboard) — 대소문자 변환, 줄 정렬, URL·Base64, JSON 정리, SHA-256 등. 최근 15개 항목의 기록도 제공합니다.
• 메모장(Scratchpad) — 입력하는 즉시 저장되는 떠 있는 메모 창.
• 컬러 피커(Color Picker), 생성기(Generate: UUID·비밀번호·타임스탬프·복사한 내용의 QR 코드), 세계 시계(World Clock), 월간 캘린더(Calendar).
• 사운드(Sound) — 오디오 기기 전환과 마이크 음소거. 시스템 정보(System) — CPU, 메모리, 디스크, 배터리, 가동 시간, 로컬 IP.
• AI Usage — OpenAI, Claude, Gemini API, Ollama, OpenRouter, DeepSeek, Kimi에서 각 서비스가 제공하는 사용량, 사용 금액 또는 잔액을 보여 줍니다. 이 Mac에서 Claude Code가 쓴 토큰 수와 Claude 요금제의 5시간·주간 한도를 얼마나 썼는지도 볼 수 있습니다.
• 데스크탑(Desktop) — 데스크탑 아이콘을 숨기거나, 노치를 메뉴 막대의 검은 띠 뒤로 감춥니다.
• Extra Dim — 밝기 키의 최저 단계보다 더 어둡게. 모든 Mac에서 작동합니다.

위젯
데스크탑과 알림 센터에 추가할 수 있습니다.
• Switches — 밝기 부스트, Keep Awake, Extra Dim, Extra Dock 등을 켜고 끕니다. Pro 도구의 스위치에는 Pro가 필요합니다.
• Timer & Focus — 위젯에서 시작하고, 일시 정지하고, 멈춥니다.
• AI Usage, System, World Clock — 한눈에 확인합니다.

Pro 도구
• 스크린샷(Screenshot) — 영역·창·전체 화면을 캡처하고 화살표, 사각형, 텍스트, 형광펜, 모자이크, 검게 가리기, 자르기로 마크업한 뒤 복사하거나 저장합니다.
• 화면 속 텍스트 복사(Copy Text from Screen)와 QR 코드·바코드 읽기(Scan QR Code from Screen). Mac에서 인식하며 업로드하지 않습니다.
• 클립보드 관리자 — 200개 항목, 검색, 고정, 종료 후에도 보관(선택 사항).
• 파일 선반(File Shelf) — 파일을 떠 있는 선반에 잠시 올려 두세요. 이미지를 JPEG·PNG·HEIC로 변환하고, 크기를 조절하고, 위치 정보를 지우고, PDF를 합칠 수 있습니다. 새 파일을 저장할 위치는 매번 직접 고릅니다.
• 앱별 음량(App Volume) — 앱마다 음소거부터 200%까지.
• Bluetooth — 페어링된 기기를 클릭 한 번으로 연결하거나 연결 해제합니다.
• 배경 창 어둡게 하기(Dim Background Windows) — 맨 앞 앱을 제외한 모든 창을 어둡게 합니다.
• Extra Dock — 앱, 파일, 폴더, 웹사이트를 올려 두는 두 번째 Dock. 원하는 화면에 두거나 화면 가장자리에 숨겨 둘 수 있습니다.
• 메뉴 막대 아이콘 숨기기(Hide Menu Bar Icons) — macOS 26 이하.
• 단축어(Shortcuts) — 내 단축어를 메뉴 막대에서 실행합니다.
• 다음 회의(Next Meeting) — 다가오는 일정을 보여 주고, 화상 회의에 클릭 한 번으로 참여합니다. 일정은 월간 캘린더에도 표시됩니다.

디스플레이 도구(Pro)
• XDR 밝기 부스트 — Liquid Retina XDR 디스플레이를 갖춘 14형·16형 MacBook Pro 또는 Pro Display XDR에서, macOS가 일상적인 콘텐츠에 걸어 두는 밝기 한도 이상으로 화면을 밝힙니다. 색 보정은 그대로 유지되며, 디스플레이가 뜨거워지면 스스로 밝기를 낮춥니다. 메뉴, 키보드 단축키, 단축어 앱, Spotlight, Siri로 켜고 끌 수 있습니다.
• 따뜻한 색(Warmth) — 하루 종일 또는 밤에만 더 따뜻한 흰색으로. 모든 Mac에서 작동합니다.

지원 Mac
밝기 부스트를 제외한 모든 도구는 macOS 15.6 이상의 모든 Mac에서 작동합니다(메뉴 막대 아이콘 숨기기는 macOS 26 이하에서만). 밝기 부스트에는 HDR 여유(헤드룸)가 있는 디스플레이가 필요하며, MacBook Air, iMac, 일반 외장 모니터에는 없습니다. 구매 전에 무료 체험 기간 동안 내 Mac에서 작동하는지 확인해 주세요.

개인정보 보호 및 권한
계정이 필요 없습니다. 권한은 해당 도구를 처음 사용할 때만 요청합니다. 스크린샷과 화면 속 텍스트·코드 읽기에는 화면 기록, 다음 회의에는 캘린더, Bluetooth에는 Bluetooth, App Volume에는 시스템 오디오 녹음 권한이 필요합니다. App Volume은 앱의 소리를 MaxCandela를 거쳐 실시간으로 내보낼 뿐 녹음하지 않습니다. 파일 선반은 직접 끌어다 놓은 파일만 엽니다. 이 도구들이 읽은 내용은 Mac 밖으로 나가지 않습니다. AI Usage는 연결한 키를 해당 서비스에만 보냅니다. 클립보드 기록은 직접 켜기 전까지 꺼져 있으며, 암호 관리자의 항목은 건너뜁니다.

가격
무료로 다운로드할 수 있으며, 15가지 무료 도구와 위젯은 계속 무료입니다. MaxCandela Pro는 처음 다운로드한 날부터 14일간 무료로 체험할 수 있고, 이후 일회성 구매(MaxCandela Pro Lifetime) 또는 월간 구독(MaxCandela Pro Monthly)을 선택할 수 있습니다. 구독은 App Store 계정 설정에서 해지할 때까지 매월 자동 갱신됩니다. 한 번 구매하면 같은 Apple 계정으로 로그인한 모든 Mac에서 사용할 수 있습니다.

앱은 영어로만 제공됩니다.

이용 약관(EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
개인정보 처리방침: https://maxcandela.com/privacy/
```

### What's New in This Version

```
새로운 기능: 위젯(무료)
데스크탑과 알림 센터에서 쓰는 MaxCandela 위젯 6가지가 추가되었습니다. Control 키를 누른 채 데스크탑을 클릭하고 '위젯 편집'을 선택한 다음 MaxCandela를 선택하세요. 메뉴 위쪽의 Add Desktop Widgets에서도 방법을 볼 수 있습니다.

• Switches: 밝기 부스트, Keep Awake, Extra Dim, 데스크탑 아이콘 숨기기, 배경 창 어둡게 하기, Extra Dock을 클릭 한 번으로 켜고 끕니다. 아이콘만 있는 작은 위젯도 있습니다.
• Timer & Focus: 타이머나 Focus를 위젯에서 시작하고, 일시 정지하고, 건너뛰고, 멈출 수 있습니다. 남은 시간도 표시됩니다.
• AI Usage: Claude 요금제의 한도를 고리 모양으로 보여 주고, 연결한 다른 계정의 사용량이나 잔액도 보여 줍니다.
• System: CPU, 메모리, 디스크 여유 공간, 배터리.
• World Clock: 선택한 도시의 시간.

Pro 도구의 스위치를 쓰려면 메뉴에서와 마찬가지로 Pro가 필요합니다. 버튼이 아닌 곳을 클릭하면 MaxCandela 메뉴가 열립니다.

새로운 기능: AI Usage(무료)
사용 중인 AI 서비스의 사용량, 사용 금액, 잔액을 각 서비스의 대시보드를 열지 않고 확인하세요. OpenAI, Anthropic(Claude), Gemini API, Ollama, OpenRouter, DeepSeek, Kimi를 지원하며, 표시되는 항목은 서비스마다 다릅니다. AI Usage > Link an Account를 선택하고 해당 서비스의 키를 붙여 넣으세요. Gemini는 Google 계정으로 로그인합니다. Show in Menu Bar를 선택하면 수치가 메뉴 막대 아이콘 옆에 표시됩니다.

Claude Code를 쓰신다면 해당 폴더를 연결해 이 Mac에서 사용한 토큰 수(최근 1시간, 5시간, 7일)를 볼 수 있습니다. Claude Pro, Max, Ultra 요금제에서는 Claude Code > Show Plan Limits로 5시간 한도와 주간 한도를 얼마나 썼는지, 언제 초기화되는지도 볼 수 있습니다. Claude가 직접 제공하는 수치입니다. Turn On을 선택하면 .claude 폴더에 있는 Claude Code의 상태 표시줄에 작은 스크립트가 추가되고, Turn Off Plan Limits를 선택하면 제거됩니다.

키는 Mac의 키체인에 보관되며 해당 서비스로만 전송됩니다. 저희에게는 아무것도 전송되지 않습니다.

새로운 기능: Extra Dock(Pro)
원하는 앱, 폴더, 파일, 웹사이트를 올려 두는 두 번째 Dock입니다. 화면 어디에나 둘 수 있고, 화면 가장자리에 숨겨 두었다가 포인터를 가져가면 나타나게 할 수도 있습니다. Extra Dock > Show Extra Dock으로 켭니다.

• 추가: 앱, 폴더, 파일 또는 브라우저의 링크를 끌어다 놓거나, 오른쪽 클릭한 뒤 Add App, Add Folder or File, Add Website를 선택하세요.
• 제거와 순서 변경: 아이콘을 오른쪽 클릭하고 Remove from Dock을 선택하면 제거되고, 드래그하면 순서가 바뀝니다.
• 이동: 포인터를 올렸을 때 끝에 나타나는 핸들을 드래그하세요.
• 숨기기: 오른쪽 클릭한 뒤 Hide Extra Dock을 선택하세요. 사용법은 같은 메뉴의 How to Use the Extra Dock에 있습니다.

새로운 기능: Search Tools
이름을 입력해 원하는 도구나 설정을 찾을 수 있습니다. Tools의 첫 번째 줄인 Search Tools를 선택하고 몇 글자를 입력한 뒤 Return 키를 누르면 실행됩니다.

그 밖의 변경 사항
• maxcandela:// 링크나 단축어로 부스트를 끌 때 가끔 몇 초씩 늦어지던 문제를 해결했습니다.
• VoiceOver 등 손쉬운 사용 도구로 메뉴 막대 아이콘을 눌러 메뉴를 열 수 있습니다.
• App Volume에서 Google Chrome이 보조 프로세스의 이름이 아닌 자체 이름으로 표시됩니다.
• 버그 수정 및 내부 개선.

버전 1에서 업데이트하시나요?
MaxCandela가 메뉴 막대 도구 모음이 되었습니다. 익숙한 태양 아이콘 하나에 Mac 도구 29가지, 그중 15가지는 무료입니다. 밝기 부스트도 그대로 있고, 지금처럼 아이콘을 클릭해 켜고 끌 수 있습니다. 메뉴는 더블 클릭이나 오른쪽 클릭으로 열립니다. Options에서 바꿀 수 있습니다.
```

---

## Simplified Chinese (zh-Hans)

Check: “录屏” and “系统录音” (permission names in 系统设置), 拷贝 vs 复制
(Apple writes 拷贝; most people search 复制), and the keywords 截屏 / 护眼.
New 2026-12-18: 程序坞 (Apple's word for the Dock), 钥匙串, 密钥, “token” left
in English, 手柄 (the dock's grab handle) and 右键点按 vs 辅助点按.
New 2026-12-21: 编辑小组件 (the macOS menu item), 通知中心, 套餐, 限额 and 状态栏
(Claude Code's status line).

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
29 款 Mac 工具集中在菜单栏的一个图标里，其中 15 款免费，包括 AI Usage。Pro 版提供带标注的截图、第二个程序坞、按 App 调节音量和 XDR 亮度增强。
```

### Description

```
MaxCandela 把 29 款 Mac 工具放进菜单栏的一个图标里，输入名称即可搜索，还提供桌面小组件。其中 15 款永久免费，Pro 可免费试用 14 天。

免费工具
• 防休眠（Keep Awake）—— 让屏幕保持唤醒 30 分钟、几个小时，或直到你手动关闭。
• 计时器（Timer）与 Focus —— 倒计时，或 25/5、50/10、90/20 分钟的工作与休息循环，剩余时间显示在菜单栏。
• 休息提醒（Breaks）—— 每使用屏幕 20 到 60 分钟，提醒你远眺 20 秒，不会打断你正在输入的 App。
• 剪贴板工具（Clipboard）—— 大小写转换、按行排序、URL 与 Base64、JSON 格式化、SHA-256 等，另有 15 条历史记录。
• 便笺（Scratchpad）—— 浮动的笔记窗口，边输入边保存。
• 取色器（Color Picker）、生成器（Generate：UUID、密码、时间戳、所拷贝内容的二维码）、世界时钟（World Clock）、月历（Calendar）。
• 声音（Sound）—— 切换音频设备、将麦克风静音。系统（System）—— CPU、内存、磁盘、电池、运行时间和本地 IP。
• AI Usage —— 查看 OpenAI、Claude、Gemini API、Ollama、OpenRouter、DeepSeek 和 Kimi 的用量、花费或余额（以各服务提供的数据为准），以及 Claude Code 在这台 Mac 上使用的 token 数，和你的 Claude 套餐 5 小时与每周限额的使用情况。
• 桌面（Desktop）—— 隐藏桌面图标，或用菜单栏上的一条黑色背景把刘海藏起来。
• Extra Dim —— 比亮度键的最低档更暗，所有 Mac 均可使用。

小组件
可添加到桌面和通知中心：
• Switches —— 开关亮度增强、Keep Awake、Extra Dim、Extra Dock 等。Pro 工具的开关需要 Pro。
• Timer & Focus —— 直接在小组件上开始、暂停和停止。
• AI Usage、System 和 World Clock —— 一目了然。

Pro 工具
• 截图（Screenshot）—— 截取区域、窗口或整个屏幕，再用箭头、矩形、文字、荧光笔、马赛克、涂黑和裁剪进行标注，然后拷贝或存储。
• 拷贝屏幕上的文字（Copy Text from Screen），识别屏幕上的二维码和条形码（Scan QR Code from Screen）。在 Mac 本地识别，不上传。
• 剪贴板管理器 —— 200 条记录、搜索、置顶，可选择在退出后保留。
• 文件架（File Shelf）—— 把文件暂放在浮动的文件架上。可将图片转换为 JPEG、PNG 或 HEIC，调整尺寸，移除位置信息，合并 PDF。新文件存储到哪里，每次都由你选择。
• 按 App 调节音量（App Volume）—— 每个 App 的音量，从静音到 200%。
• 蓝牙（Bluetooth）—— 一键连接或断开已配对的设备。
• 调暗后台窗口（Dim Background Windows）—— 调暗最前端 App 以外的所有窗口。
• Extra Dock —— 第二个程序坞，可放置 App、文件、文件夹和网站；可放在任意屏幕上，也可隐藏在屏幕边缘。
• 隐藏菜单栏图标（Hide Menu Bar Icons）—— 支持 macOS 26 及更早版本。
• 快捷指令（Shortcuts）—— 从菜单栏运行你的快捷指令。
• 下一个会议（Next Meeting）—— 显示即将开始的日程，一键加入视频通话；日程也会显示在月历中。

显示工具（同属 Pro）
• XDR 亮度增强 —— 在配备 Liquid Retina XDR 显示屏的 14 英寸或 16 英寸 MacBook Pro，或 Pro Display XDR 上，让日常内容突破 macOS 通常设定的亮度上限。色彩保持校准准确，显示屏变热时会自动回落。可通过菜单、键盘快捷键、“快捷指令”App、Spotlight 或 Siri 开关。
• 暖色（Warmth）—— 让白色更暖，可全天开启或仅在夜间开启。所有 Mac 均可使用。

适用的 Mac
除亮度增强外，所有工具均可在装有 macOS 15.6 或更高版本的任何 Mac 上使用（隐藏菜单栏图标仅支持 macOS 26 及更早版本）。亮度增强需要具备 HDR 余量的显示屏；MacBook Air、iMac 和普通外接显示器没有。购买前请在免费试用期内确认它在你的 Mac 上有效。

隐私与权限
无需注册账户。只有在首次使用需要权限的工具时才会请求：截图以及读取屏幕上的文字和二维码需要“录屏”权限，下一个会议需要“日历”权限，蓝牙需要“蓝牙”权限，App Volume 需要“系统录音”权限——它只是实时把 App 的声音经由 MaxCandela 播放出来，从不录制。文件架只会打开你拖入的文件。这些工具读取的内容不会离开你的 Mac。AI Usage 只会把你关联的密钥发送给对应的服务。剪贴板历史在你开启之前保持关闭，并会跳过密码管理器中的项目。

价格
免费下载，15 款免费工具和小组件一直免费。MaxCandela Pro 自首次下载之日起可免费试用 14 天，之后可选择一次性买断（MaxCandela Pro Lifetime）或按月订阅（MaxCandela Pro Monthly）。订阅每月自动续订，直到你在 App Store 账户设置中取消。一次购买，即可用于登录同一 Apple 账户的所有 Mac。

App 界面仅提供英文。

使用条款（EULA）：https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
隐私政策：https://maxcandela.com/privacy/
```

### What's New in This Version

```
新功能：小组件（免费）
六款 MaxCandela 小组件，可添加到桌面和通知中心。按住 Control 键点按桌面，选取“编辑小组件”，再选取 MaxCandela。菜单靠上位置的 Add Desktop Widgets 也会显示这些步骤。

• Switches：一键开关亮度增强、Keep Awake、Extra Dim、隐藏桌面图标、调暗后台窗口和 Extra Dock。另有只显示图标的小尺寸版本。
• Timer & Focus：在小组件上开始计时器或 Focus，可暂停、跳过或停止，并查看剩余时间。
• AI Usage：以圆环显示 Claude 套餐的限额，并显示其他已关联账户的用量或余额。
• System：CPU、内存、磁盘可用空间和电池。
• World Clock：你所选城市的时间。

与菜单中一样，Pro 工具的开关需要 Pro。点按小组件上按钮以外的位置，会打开 MaxCandela 的菜单。

新功能：AI Usage（免费）
无需打开各家的控制台，就能查看你在 AI 服务上的用量、花费或余额。支持 OpenAI、Anthropic（Claude）、Gemini API、Ollama、OpenRouter、DeepSeek 和 Kimi，各服务显示的项目不尽相同。选取 AI Usage > Link an Account，粘贴该服务的密钥即可；Gemini 则使用 Google 账号登录。选取 Show in Menu Bar，数字就会显示在菜单栏图标旁边。

如果你使用 Claude Code，关联它的文件夹后，就能看到它在这台 Mac 上最近 1 小时、5 小时和 7 天使用的 token 数。如果你订阅了 Claude Pro、Max 或 Ultra，选取 Claude Code > Show Plan Limits，还能看到 5 小时限额和每周限额已用多少、何时重置。这些是 Claude 自己提供的数字：选取 Turn On 会在 .claude 文件夹中为 Claude Code 的状态栏添加一个小脚本，选取 Turn Off Plan Limits 会将其移除。

密钥保存在 Mac 的钥匙串中，只会发送给它所属的服务，不会发送给我们。

新功能：Extra Dock（Pro）
第二个程序坞，用来放置你选择的 App、文件夹、文件和网站。可以放在屏幕上的任意位置，也可以隐藏在屏幕边缘，等指针移过去时再出现。选取 Extra Dock > Show Extra Dock 即可开启。

• 添加：把 App、文件夹、文件或浏览器中的链接拖到上面；或者右键点按它，选取 Add App、Add Folder or File 或 Add Website。
• 移除或重新排序：右键点按图标并选取 Remove from Dock，或直接拖移图标。
• 移动：把指针移到 Extra Dock 上，拖移末端出现的手柄。
• 隐藏：右键点按它并选取 Hide Extra Dock。同一菜单中还有 How to Use the Extra Dock。

新功能：Search Tools
输入名称即可找到任何工具或设置。选取 Tools 下的第一行 Search Tools，输入几个字母，再按 Return 键运行。

其他改进
• 通过 maxcandela:// 链接或快捷指令关闭亮度增强时，不再偶尔延迟几秒。
• VoiceOver 等辅助功能现在可以通过菜单栏图标打开菜单。
• App Volume 现在以 Google Chrome 自己的名称显示它，而不是它的某个辅助进程。
• 错误修复和内部改进。

从版本 1 更新？
MaxCandela 现已成为菜单栏工具箱：同一个太阳图标里有 29 款 Mac 工具，其中 15 款免费。亮度增强功能依然保留，点按图标仍会开关它；连按两次或右键点按会打开菜单。可在 Options 中更改。
```

---

## Spanish (Mexico) (es-MX)

Check: "Grabación de pantalla" and "Grabación de audio del sistema"
(permission names in Configuración del Sistema), "ícono" (accented, the usual
spelling in Mexico) and "Cuenta de Apple", "administrador" for *manager*
(Mexico) rather than "gestor" (Spain), and "la MacBook Pro / las Mac" (feminine,
as Apple Latin America writes it). New 2026-12-18: "Llavero" (Keychain),
"clave" for an API key, "tirador" (the dock's grab handle), "saldo" and
"Retorno" for the Return key. New 2026-12-21: "Editar widgets" (the macOS menu
item), "centro de notificaciones", "línea de estado" (Claude Code's status
line) and "tecnologías de asistencia".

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
29 herramientas para Mac en un ícono de la barra de menús; 15 gratis, como AI Usage. Pro agrega capturas con anotaciones, un segundo Dock, volumen por app y brillo XDR.
```

### Description

```
MaxCandela reúne 29 herramientas para Mac en un ícono de la barra de menús, con búsqueda por nombre y widgets para el escritorio. 15 son gratis, sin límite de tiempo. Pro se prueba gratis 14 días.

GRATIS
• Mantener despierto (Keep Awake) — la pantalla sigue encendida un tiempo fijo o hasta que lo desactives.
• Temporizador (Timer) y Focus — cuenta regresiva o ciclos de trabajo y descanso (25/5, 50/10, 90/20 min).
• Descansos (Breaks) — cada 20 a 60 minutos de pantalla, un aviso para mirar a lo lejos 20 segundos.
• Herramientas del portapapeles (Clipboard) — mayúsculas/minúsculas, ordenar líneas, URL, Base64, JSON, SHA-256 y más; historial de 15 elementos.
• Bloc de notas (Scratchpad), selector de color (Color Picker), reloj mundial (World Clock), calendario del mes (Calendar).
• Generador (Generate) — UUID, contraseña, marca de tiempo, código QR del portapapeles.
• Sonido (Sound) — cambia de dispositivo y silencia el micrófono. Sistema (System) — CPU, memoria, disco, batería, IP local.
• AI Usage — uso, gasto o saldo en OpenAI, Claude, la API de Gemini, Ollama, OpenRouter, DeepSeek y Kimi, los tokens de Claude Code y los límites (5 horas y semana) de tu plan de Claude.
• Escritorio (Desktop) — oculta los íconos del escritorio o el notch.
• Extra Dim — más oscuro de lo que permiten las teclas de brillo.

WIDGETS
Para el escritorio y el centro de notificaciones:
• Switches — activa o desactiva el aumento de brillo, Keep Awake, Extra Dim, Extra Dock y más. Los de Pro requieren Pro.
• Timer & Focus — inicia, pausa y detén.
• AI Usage, System y World Clock de un vistazo.

PRO
• Captura de pantalla (Screenshot) — zona, ventana o pantalla completa, con flechas, texto, resaltador, pixelado, bloques negros y recorte.
• Copia texto y lee códigos QR y de barras en pantalla (Copy Text / Scan QR Code from Screen); se reconocen en tu Mac.
• Administrador del portapapeles — 200 elementos, búsqueda, fijados y guardado opcional.
• Estante de archivos (File Shelf) — convierte imágenes a JPEG, PNG o HEIC, cambia su tamaño, quita la ubicación y combina PDF.
• Volumen por app (App Volume, 0–200 %), Bluetooth con un clic, atenuar ventanas en segundo plano (Dim Background Windows).
• Extra Dock — un segundo Dock para apps, archivos, carpetas y sitios web.
• Ocultar íconos de la barra de menús (Hide Menu Bar Icons, hasta macOS 26), Atajos (Shortcuts), Próxima reunión (Next Meeting) con videollamadas a un clic.
• Aumento de brillo XDR — en una MacBook Pro de 14 o 16 pulgadas con pantalla Liquid Retina XDR, o en un Pro Display XDR, supera el límite de brillo que macOS impone al contenido cotidiano. Colores fieles; se modera cuando la pantalla se calienta.
• Calidez (Warmth) — un blanco más cálido, todo el día o solo de noche.

MAC COMPATIBLES
Salvo indicación contraria, cualquier Mac con macOS 15.6 o posterior. El aumento necesita una pantalla con margen HDR: MacBook Air, iMac y monitores externos comunes no lo tienen. Compruébalo durante la prueba, antes de comprar.

PRIVACIDAD Y PERMISOS
Sin cuenta. Cada permiso se pide solo la primera vez que usas la herramienta que lo necesita: Grabación de pantalla (captura, texto y códigos), Calendarios (Próxima reunión), Bluetooth y Grabación de audio del sistema (Volumen por app: en vivo, nunca se graba). Nada de lo que leen estas herramientas sale de tu Mac. AI Usage envía cada clave solo a su propio servicio.

PRECIOS
Descarga gratuita; las 15 herramientas gratis y los widgets lo siguen siendo. MaxCandela Pro es gratis 14 días desde tu primera descarga; después, elige una compra única (MaxCandela Pro Lifetime) o una suscripción mensual (MaxCandela Pro Monthly), que se renueva automáticamente cada mes hasta que la canceles en la configuración de tu cuenta de App Store. Una compra sirve para todas las Mac con tu Cuenta de Apple.

La app solo está en inglés.

Términos de uso (EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Política de privacidad: https://maxcandela.com/privacy/
```

### What's New in This Version

```
NUEVO: WIDGETS (GRATIS)
Seis widgets de MaxCandela para el escritorio y el centro de notificaciones. Haz clic en el escritorio con la tecla Control presionada, elige "Editar widgets" y luego MaxCandela. "Add Desktop Widgets", en la parte superior del menú, muestra los pasos.

• Switches: activa o desactiva con un clic el aumento de brillo, Keep Awake, Extra Dim, los íconos del escritorio, la atenuación de ventanas en segundo plano y Extra Dock. También como widget pequeño, solo con íconos.
• Timer & Focus: inicia, pausa, salta o detén desde el widget.
• AI Usage: los límites de tu plan de Claude como anillos, y el uso o el saldo de tus otras cuentas vinculadas.
• System: CPU, memoria, espacio libre en disco y batería.
• World Clock: la hora en tus ciudades.

El botón de una herramienta Pro requiere Pro, igual que en el menú. Un clic en cualquier otra parte del widget abre el menú de MaxCandela.

NUEVO: AI USAGE (GRATIS)
Consulta tu uso, tu gasto o tu saldo en tus servicios de IA sin abrir sus paneles: OpenAI, Anthropic (Claude), la API de Gemini, Ollama, OpenRouter, DeepSeek y Kimi. Elige AI Usage > Link an Account y pega una clave de ese servicio; para Gemini, inicia sesión con Google. "Show in Menu Bar" pone una cifra junto al ícono de la barra de menús.

Si usas Claude Code, vincula su carpeta para ver los tokens que usó en esta Mac en la última hora, las últimas cinco horas y los últimos siete días. Con un plan Claude Pro, Max o Ultra, Claude Code > Show Plan Limits también muestra cuánto has usado de tus límites de 5 horas y semanal, y cuándo se reinician. Son las cifras del propio Claude: "Turn On" agrega un pequeño script a la línea de estado de Claude Code, en tu carpeta .claude, y "Turn Off Plan Limits" lo quita.

Tus claves se quedan en el Llavero de tu Mac y solo se envían al servicio al que pertenecen. A nosotros no se nos envía nada.

NUEVO: EXTRA DOCK (PRO)
Un segundo Dock para las apps, carpetas, archivos y sitios web que elijas, en cualquier parte de la pantalla u oculto en un borde hasta que acerques el puntero. Actívalo con Extra Dock > Show Extra Dock.

• Agregar: suelta encima una app, una carpeta, un archivo o un enlace del navegador, o haz clic derecho y elige "Add App", "Add Folder or File" o "Add Website".
• Quitar o reordenar: haz clic derecho en un ícono y elige "Remove from Dock", o arrastra los íconos.
• Mover: coloca el puntero sobre el dock y arrastra el tirador que aparece en su extremo.
• Ocultar: haz clic derecho y elige "Hide Extra Dock". "How to Use the Extra Dock" está en el mismo menú.

NUEVO: SEARCH TOOLS
Encuentra una herramienta o un ajuste por su nombre: elige "Search Tools", la primera fila de Tools, escribe unas letras y presiona Retorno.

ADEMÁS
• El aumento se apaga sin demoras ocasionales desde un enlace maxcandela:// o un atajo.
• VoiceOver y otras tecnologías de asistencia pueden abrir el menú desde el ícono.
• App Volume muestra Google Chrome con su propio nombre.
• Corrección de errores y mejoras internas.

¿ACTUALIZAS DESDE LA VERSIÓN 1?
MaxCandela ahora es una caja de herramientas para la barra de menús: 29 herramientas para Mac bajo el mismo ícono de sol, 15 de ellas gratis. Un clic en el ícono sigue activando o desactivando el aumento de brillo; doble clic o clic derecho abre el menú. Puedes cambiarlo en Options.
```
