---
name: progctl
description: >-
  複数ファイルのダウンロードや変換など、数分以上かかる作業をバックグラウンドで実行する時に使用する。progctl に作業を登録して進捗を記録し、Waybar のアイコンとツールチップでユーザーが進み具合を見られるようにしてから、nohup で起動して progctl wait で完了を待つ。「ダウンロードして」「まとめて落として」「バックグラウンドで」「時間がかかる処理」「進捗を表示して」「今どこまで進んだ？」で起動する。数十秒で終わる作業や、進み具合を数えられない 1 コマンドだけの作業には使用しない。
---

# progctl でバックグラウンドの作業を進める

progctl は作業の進捗を `$XDG_RUNTIME_DIR/progctl/` に記録する CLI。状態が変わるたびにフックが動き、Waybar の `custom/progctl` が再描画される。デスクトップ通知は出さない。詳しい仕様は `progctl --help` と https://github.com/pithos-day/progctl の docs/ を参照。

## id の書き方
- ユーザーへの報告では、作業の id を必ず `task:<id>`（例: `task:9a73a514`）と書く。8 文字の hex はコミットの短いハッシュと同じ形で紛らわしいため。Waybar のツールチップも同じ表記になっている
- progctl のコマンドには接頭辞を付けず、id だけを渡す（`progctl wait 9a73a514`）

## 手順

### 1. 総量と単位を決める
- 複数ファイル: `--total <ファイル数> --unit files`。1 件終わるごとに `--inc 1` する（既定はこれ）
- 1 つの大きなファイル: `--total <バイト数> --unit bytes`。総量は `curl -sIL <url>` の Content-Length で取る。取れなければ `--total` を省略し、分かった時点で `update --total N` する
- 総量が事前に分からない作業も `--total` を省略して登録する（ツールチップにはバーの代わりに「7 items（総量不明）」のように数だけが出る）

### 2. 作業スクリプトを書く
作業の本体はスクリプトファイルにして、scratchpad など作業用のディレクトリに置く。id は第 1 引数で受け取る。

```sh
#!/bin/sh
# 使い方: download.sh <id> <保存先> <URL リストのファイル>
id=$1 dest=$2 list=$3
failed=0
while IFS= read -r url; do
    [ -n "$url" ] || continue
    name=${url##*/}
    if curl -fsSL --retry 3 -o "$dest/$name" "$url"; then
        progctl update "$id" --inc 1 --message "$name"
    else
        failed=$((failed + 1))
        progctl update "$id" --inc 1 --message "失敗: $name"
    fi
done < "$list"

if [ "$failed" -eq 0 ]; then
    progctl finish "$id" --message "完了"
else
    progctl finish "$id" --status fail --message "$failed 件失敗"
fi
```

- **どの経路で終わっても必ず `finish` する。** 途中で `exit` する箇所があるなら、`trap 'progctl finish "$id" --status fail --message "中断"' INT TERM` なども入れる。finish されない作業は、プロセスが消えて stale になるまで Waybar に残る
- 失敗した件も `--inc 1` で数え、バーが 100% に届くようにする。失敗の有無は finish の `--status` で表す
- `--message` には今処理しているファイル名など、短い文字列を入れる（Waybar のツールチップに出る）
- バイト単位で進める場合は、ダウンロードと並行してファイルサイズを数秒おきに `update --done <サイズ>` するループを回し、ダウンロードが終わったら止める。update のたびに Waybar が再描画されるので、間隔は 2 秒以上空ける

### 3. 登録して起動する
```sh
id=$(progctl start --label "<ユーザーに分かる短い説明>" --total 12 --unit files)
nohup sh /path/to/download.sh "$id" "$dest" /path/to/urls.txt > /path/to/download.log 2>&1 &
progctl update "$id" --pid $!
```

- **`--pid` は必ず設定する。** 設定しないと、スクリプトが落ちても stale にならず、`wait` が戻らない
- `--label` は Waybar のツールチップに出る。「ISO 3 件」「データセット 12 ファイル」のように、何の作業か分かる短い日本語にする
- ログはファイルに残し、失敗したときに読めるようにする

### 4. 完了を待つ
Bash ツールを `run_in_background` で使い、`progctl wait` を 1 回だけ呼ぶ。ポーリングのループを自分で書いたり、Monitor を使ったりしない。

```sh
progctl wait "$id" --timeout 6h
```

- `--timeout` は見込みの所要時間に余裕を持たせた値にし、Bash ツールの `timeout` もそれより長くする（上限は `BASH_MAX_TIMEOUT_MS` の 24 時間）
- 待っている間は他の作業を続けてよい。wait が終わると Bash ツールの完了通知が届く

| 終了コード | 意味 | 次にすること |
|---|---|---|
| 0 | ok | 結果を確かめて報告する |
| 4 | fail | ログを読み、失敗した件と原因を報告する |
| 5 | stale | スクリプトが finish せずに落ちた。ログを読んで原因を調べる |
| 6 | timeout | まだ running。`progctl get "$id"` で進み具合を見て、もう一度 wait するかユーザーに相談する |
| 3 | id が存在しない | 誰かが記録を消した。ログと保存先を見て状況を確かめる |

### 5. 報告する
`task:<id>`、保存先、件数、失敗した件（あれば）を報告する。起動した時点でも、`task:<id>` と label を伝えておく。記録は残しておく（Waybar には running と stale しか出ないので、ok / fail は表示の邪魔にならない）。

## 進み具合を聞かれたとき
`progctl list` で実行中の作業を、`progctl get <id>` で 1 件を確認して答える。別のセッションが起動した作業も見える。

## 注意
- 他のセッションやユーザーの作業の記録を `update` / `finish` / `clean` しない。`clean` はユーザーに頼まれたときだけ実行する
- テストや動作確認で progctl を呼ぶときは `PROGCTL_NO_HOOKS=1` を付け、作った記録は最後に finish しておく。付けないと、本物の Waybar が反応する
