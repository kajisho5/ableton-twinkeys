# App Store の文面（日本語）— TwinKeys Remote 1.2.1

App Store Connect（アップストア コネクト。App Store に出すための Apple のサイト）の「日本語」のページに貼る文面です。灰色の枠の中身を、そのままコピーして貼ってください。英語の文面は [metadata-en.md](metadata-en.md)、出し方の手順は [submit-steps.md](submit-steps.md) にあります。

**自動で入れるとき：** GitHub Actions の「appstore-prepare」（`scripts/asc_appstore.py`）は、この文面ではなく [listing.json](listing.json) の文面を App Store Connect に入れます。文面を直すときは、このファイルと listing.json の両方を直してください（`python3 scripts/asc_appstore.py --check` が、2つが違うと知らせます）。

- アプリ：TwinKeys Remote（バンドル ID `io.github.kajisho5.twinkeys.remote`、App Store Connect の Apple ID 6832469018）
- バージョン：1.2.1、iOS 17 以降、iPhone と iPad（Apple Watch アプリつき、watchOS 10 以降）
- 価格：**1,000円（有料のアプリ）**。基準の国は日本で、ほかの国の値段は Apple が為替と税に合わせて自動で決めます。アプリ内課金はありません。（[Set a price](https://developer.apple.com/help/app-store-connect/manage-app-pricing/set-a-price)）Mac の TwinKeys は今までどおり無料・オープンソースです。iPhone アプリのソースコードも GitHub で公開しています（MIT License）。
- 文字数は、この文面を作ったあとにプログラムで数えた数です（全角も半角も1文字）。キーワードだけは「バイト」で数えます（日本語の1文字は3バイト、英数字とカンマは1バイト）。

## 上限（Apple の公式ページで確かめたもの、2026年11月12日）

| 項目 | 上限 | 出典 |
|---|---|---|
| 名前 | 2〜30文字 | [App information](https://developer.apple.com/help/app-store-connect/reference/app-information/app-information) |
| サブタイトル | 30文字 | 同上 |
| プロモーション用テキスト | 170文字 | [Platform version information](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information) |
| 説明 | 4000文字（HTML は使えない） | 同上 |
| キーワード | 100バイト。1語は3文字以上。アプリ名・会社名と同じ語は不要。ほかのアプリ名・会社名は禁止 | 同上 |
| このバージョンの新機能 | 4000文字。**最初のバージョンには出ない欄** | 同上 |
| App Review へのメモ | 4000バイト | 同上 |
| 名前の30文字、商標を詰め込まない、サブタイトルでほかのアプリにふれない | — | [App Review Guidelines 2.3.7](https://developer.apple.com/app-store/review/guidelines/#accurate-metadata) |

## 1. 名前（App Name）

上限 30文字 ・ 今の文字数 **15**

```text
TwinKeys Remote
```

英語と同じ名前にします。

## 2. サブタイトル（Subtitle）

上限 30文字 ・ 今の文字数 **22**

```text
2台の Mac を同時に操作する本番リモコン
```

Apple のルール（2.3.7）で、サブタイトルにはほかのアプリの名前を入れられないので、「Live」は入れていません。

## 3. プロモーション用テキスト（Promotional Text）

上限 170文字 ・ 今の文字数 **92**

```text
GO ひとつで、メインとバックアップの2台の Mac の Ableton Live や QLab を同時に進めます。進行表のような新しい画面で、次のシーンと2台の状態がいつも見えます。
```

この欄は、審査に出し直さなくても、あとからいつでも書き換えられます。

## 4. 説明（Description）

上限 4000文字 ・ 今の文字数 **1838**（4306バイト）

```text
TwinKeys Remote は、2台の Mac（メインとバックアップ）で同じ Ableton Live のセットや QLab のワークスペースを動かして本番をする、音響オペレーターのためのリモコンです。iPhone・iPad で押した操作が、2台の Mac に同時に届きます。メインの Mac が止まっても、バックアップがすぐに代われます。

TwinKeys Remote は、無料の Mac アプリ「TwinKeys」（macOS 13 以降）と組み合わせて使います。先に両方の Mac に TwinKeys を入れてください。TwinKeys がないと、このアプリだけでは何もできません。

■ 画面
・セッション：クリップのます目。押すとクリップを再生、空いたます目でそのトラックを停止、シーンごとの再生もできます。再生中のクリップには残り時間が出ます。
・ミキサー：音量、パン、ミュート、ソロ、Send A・Send B。列のどこをなぞっても動きます。点線が 0 dB です。
・キー：メインの Mac のキューのキーと同じボタン。何をするか（Mac で書いたメモ）が大きく出ます。直前のキューと、バックアップに届いたかも分かります。
・GO：Live のシーンの並びを進行表として使います。再生中のシーン、残り時間、次のシーンが見えます。大きな「GO」で、選んでいるシーンを2台で再生して、次へ進みます。「前へ」「次へ」は選ぶだけで、鳴らしません。
・一覧（QLab）：キューの一覧。鳴っているキューと次のキューが分かります。GO・前へ・次へ・停止・PANIC が2台に届きます。
・設定：本番の安全のための設定と、接続の状態。
・Apple Watch：GO、シーンを選ぶ、全ノートオフ。iPhone を通して動きます。

■ 本番のために
・メインとバックアップの状態はいつも左上に、全ノートオフ（QLab では PANIC）はいつも右上にあります。
・正常なときは色を使いません。黄色は、手を出す必要があるときだけ出ます。
・本番ロック：テンポとミキサーを動かなくします。止めるもの（クリップ・シーンの再生、停止、キュー）は選べます。GO と全ノートオフは止めません。
・「停止」と「全クリップ停止」は長押しで動きます。
・フェーダーを 0 dB より上げないようにできます。
・2台で違うセットを開いていると、警告が出ます。
・メインの Mac が止まったら、iPhone からバックアップの Mac に切り替えられます（1秒長押しで確認）。
・iPhone は縦でも横でも使えます。iPad を横向きにすると、進行表、GO、ミキサー、キューのキーが1画面に並びます。

■ 安全なつながり
・使うのは手元のネットワークだけです。インターネットとアカウントは要りません。
・iPhone には Mac と同じ合言葉を入れ、Mac で4桁の番号を確かめて、一度だけ許可します。
・通信はすべて暗号化しています。

■ 用意するもの
・TwinKeys 2.2 以降を入れた Mac 2台（TwinKeys は無料）。QLab を動かすときは 2.4 以降
・両方の Mac に、Ableton Live 11 か 12 と Live 用の部品 TwinKeysBridge（TwinKeys から入れられます）、または QLab 5
・iOS 17 以降の iPhone・iPad（Mac と同じネットワークにつなぎます）。Apple Watch は watchOS 10 以降

Mac がなくても、最初の画面の「Live のサンプル」「QLab のサンプル」で、架空のデータで画面を試せます。

■ プライバシー
データを一切集めません。アカウント、利用状況の分析、広告、アプリ内課金はありません。

TwinKeys Remote は Shogo Kajiyama / SEVENTHWELL が作っています。ソースコードは GitHub で公開しています（MIT License）。

TwinKeys は非公式のツールです。Ableton 社や Figure 53 社が作ったり、認めたり、サポートしたりしているものではありません。Ableton、Live は Ableton AG の商標です。QLab は Figure 53 社の製品です。
```

## 5. キーワード（Keywords）

上限 100バイト ・ 今のバイト数 **96**

```text
キュー,舞台音響,効果音,バックアップ,ミキサー,シーン,リモコン,MIDI,cue
```

- カンマで区切り、スペースは入れません（スペースもバイトに数えられるため）。
- 「TwinKeys」「Remote」は名前に入っているので入れていません（Apple の説明では、名前と会社名はもともと検索に使われます）。
- 「Ableton」「Live」は、ほかの会社・アプリの名前なので入れていません（キーワードでは禁止）。
- 1語3文字以上のルールがあるので、「音響」「演劇」「本番」のような2文字の語は避けました。

## 6. サポート URL（Support URL）

```text
https://kajisho5.github.io/ableton-twinkeys/ja/support/
```

## 7. マーケティング URL（Marketing URL、なくてもよい）

```text
https://kajisho5.github.io/ableton-twinkeys/ja/
```

## 8. プライバシーポリシー URL（Privacy Policy URL）

```text
https://kajisho5.github.io/ableton-twinkeys/ja/privacy/
```

サポートとプライバシーのページは、サイトの変更が GitHub の main に入って公開されてから開けるようになります。審査に出す前に、iPhone の Safari で3つの URL が開けるか確かめてください（開かない URL があると審査で断られます）。

## 9. カテゴリ（Category）

- メイン（Primary）：**ミュージック（Music）**
- サブ（Secondary）：**ユーティリティ（Utilities）**

理由：Apple の説明では、ミュージックは「音楽を演奏・録音・編集するアプリ」、ユーティリティの例に「リモコン」が入っています。([App Store categories](https://developer.apple.com/app-store/categories/))

## 10. 年齢制限（Age Rating）の答え

アプリ全体で1つです（日本語・英語で分けません）。「App 情報」の「年齢制限」で「設定」を押して答えます。([手順](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating) / [項目の一覧](https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions))

| 質問のまとまり | 答え |
|---|---|
| アプリ内の制限（In-App Controls：Parental Controls、Age Assurance） | どれも選ばない |
| できること（Capabilities：Unrestricted Web Access、User-Generated Content、Social Media、Messaging and Chat、Advertising） | どれも「いいえ」 |
| 大人向けの話題（Mature Themes：Profanity or Crude Humor、Horror/Fear Themes、Alcohol, Tobacco, or Drug Use） | すべて「なし（None）」 |
| 医療・健康（Medical or Treatment Information、Health or Wellness Topics） | すべて「なし」 |
| 性的な内容（Mature or Suggestive Themes、Sexual Content or Nudity、Graphic Sexual Content） | すべて「なし」 |
| 暴力（Cartoon or Fantasy Violence、Realistic Violence、Prolonged Graphic Violence、Guns or Other Weapons） | すべて「なし」 |
| 運しだいのもの（Gambling、Simulated Gambling、Contests、Loot Boxes） | すべて「なし」または「いいえ」 |
| Age Categories and Override | Not Applicable（当てはまらない） |

これで **4+** になる見込みです。

メモ：画面に出るトラック名やメモは、その人が自分の Mac で付けたものです。ほかの人と共有する仕組み（投稿・チャットなど）はないので、User-Generated Content は「いいえ」にしています。

## 11. 著作権（Copyright）

```text
2026 Shogo Kajiyama / SEVENTHWELL
```

「©」は Apple が自動で付けるので、入れません。

## 12. このバージョンの新機能（What's New。1.4.0 の変更を書いた文面）

上限 4000文字 ・ 今の文字数 **475**

```text
・iPhone・iPad・Apple Watch の画面を新しくしました。シーンが進行表のように並び、再生中のシーン、残り時間、次のシーンが見えます。
・メインとバックアップの状態がいつも見えます。正常なときは色を使わず、手を出す必要があるときだけ黄色になります。
・iPad を横向きにすると、進行表、GO、ミキサー、キューのキーが1画面に並びます。
・QLab 5 に対応しました。GO・前へ・次へ・停止・PANIC が2台に届き、キューの一覧も見られます（Mac の TwinKeys 2.4 以降が必要です）。
・Mac がなくても画面を試せます（Live のサンプル、QLab のサンプル）。
・直したこと：通信が一瞬切れたあとに、別の画面へ変わらないようにしました。
・直したこと：つながっていないときに GO や全ノートオフを押すと、送られなかったことを知らせます。
・メインの Mac が止まったことを、約3秒で知らせます。
・直したこと：Mac に届いていない GO を、Apple Watch が「成功」と出さないようにしました。
```

**大事：** App Store で最初に出すバージョンには、この欄が出ません（Apple の説明：「最初のバージョンには使えず、2つ目以降は必須」）。TwinKeys Remote を App Store に出すのが今回はじめてなら、この文面は使わず、次のバージョンのときに使ってください。

自動で入れるとき（appstore-prepare）は、App Store に前のバージョン（出したことのあるバージョン）があるかを App Store Connect で調べ、ないときはこの欄を送りません。TwinKeys Remote 1.2.1 は App Store に出す最初のバージョンなので、今回は送られません。

## スクリーンショット

`docs/appstore/screenshots/` にあります。くわしくは [submit-steps.md](submit-steps.md) の「スクリーンショット」を見てください。画面の文字は英語（シーン名などは日本語）なので、日本語のページにも同じ画像を使います。
