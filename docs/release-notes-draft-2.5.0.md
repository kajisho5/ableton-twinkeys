# TwinKeys 2.5.0 のお知らせ文（下書き）

公開するときに `release-notes/{ja,en}/2.5.0.md` へ分けて置く。`VERSION` を main で変えると公開が始まるので、それまでは変えない。

## 日本語

### 直したこと
- 「TwinKeys Remote からの接続を受け付ける」を切り替えると、2台の Mac の接続が切れたまま戻らないことがありました。
- メインの Mac が止まったと判定するまでの時間を、6 秒から 3 秒にしました。
- 卓の引き継ぎ（試験機能）が、鳴っている側の音まで下げることがありました。
- QLab：「次へ」や「前へ」のすぐあとに GO を押すと、バックアップだけ違うキューが鳴ることがありました。
- QLab：まれに TwinKeys が固まる可能性がありました。
- 「メインに戻す」の途中で通信が切れても、メインがいなくならないようにしました。
- 戻ってきた元のメインが、古いミキサーの値を新しいメインに送らないようにしました。

### 変わったこと
- メインの画面を作り直しました。2台を左右で見比べる1つの表になり、いちばん上に今の状態を1文で出します。
- 「2台ともそろっています」は、2台の Live のセットを比べて同じだったときだけ出ます。
- 色は、手を出す必要がある所にだけ付きます。黄色が注意、赤が全ノートオフです。
- 設定を8ページに分けました。「キーを送信」「ノートを受信」「キー入力」は「設定」→「キューのキー」に移りました。送信のスイッチはメインの画面にもあります。

### 注意
- 2台とも 2.5.0 にしてください。
- 直した所は自動テストで確かめましたが、本物の QLab とヤマハの卓ではまだ試していません。本番の前にリハーサルで必ず試してください。
- 自動でアップデートされます。入れ替わるのは TwinKeys を終了したときです。

## English

### Fixed
- Switching "Allow TwinKeys Remote to connect" could leave the two Macs disconnected from each other.
- A main Mac that has stopped is now detected after 3 seconds instead of 6.
- Desk takeover (experimental) could also turn down the side that was still playing.
- QLab: pressing GO right after Next or Previous could play a different cue on the backup only.
- QLab: in rare cases TwinKeys could freeze.
- "Return to Main" no longer leaves the pair without a main if the connection drops halfway.
- A former main that comes back no longer sends its old mixer values to the new main.

### Changed
- New main window: one table compares the two Macs side by side, with the current state in one sentence at the top.
- "Both Macs are ready" appears only after the two Live sets were compared and found the same.
- Colour appears only where you need to act: yellow for attention, red for All Notes Off.
- Settings now has eight pages. "Send keys", "Receive notes" and "Key capture" moved to Settings → Cue Keys. The send switch is also in the main window.

### Notes
- Update both Macs to 2.5.0.
- The fixes are covered by automated tests, but have not been tried with a real QLab or a real Yamaha desk. Rehearse before any show.
- Updates arrive automatically. The new version is swapped in when you quit TwinKeys.
