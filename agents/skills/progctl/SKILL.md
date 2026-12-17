---
name: progctl
description: >-
  数分以上かかる処理を Bash の run_in_background や nohup で起動する前に使用する。ユーザーの依頼の言い方に関係なく、調査や開発の途中で自分の判断で始める処理にも使う（例: API のページ送りでの一覧の取得、銘柄・ファイルごとのデータ取得、レート制限で待ちながら進む取得、複数ファイルのダウンロードや変換）。progctl に作業を登録して進捗を記録し、Waybar のアイコンと、クリックで開くポップアップでユーザーが進み具合を見られるようにしてから、nohup で起動して progctl wait で完了を待つ。「ダウンロードして」「まとめて落として」「バックグラウンドで」「時間がかかる処理」「進捗を表示して」「今どこまで進んだ？」でも起動する。`task:9a73a514` のような `task:<8 文字の hex>` の id について「これは何？」「どこから呼ばれてる？」と聞かれた時にも使用する。数十秒で終わる作業や、中身を数えられない 1 回きりの処理（1 本のビルドなど）には使用しない。外から見て 1 コマンドでも、中で件数やページを順に処理するスクリプトは数えられるものとして扱い、総量が分からなくても使う。
---

# progctl でバックグラウンドの作業を進める

progctl は作業の進捗を `$XDG_RUNTIME_DIR/progctl/` に記録する CLI。状態が変わるたびにフックが動き、Waybar の `custom/progctl` が再描画される。デスクトップ通知は出さない。詳しい仕様は `progctl --help` と https://github.com/pithos-day/progctl の docs/ を参照。

## id の書き方
- ユーザーへの報告では、作業の id を必ず `task:<id>`（例: `task:9a73a514`）と書く。8 文字の hex はコミットの短いハッシュと同じ形で紛らわしいため。Waybar から開くポップアップも同じ表記になっている
- progctl のコマンドには接頭辞を付けず、id だけを渡す（`progctl wait 9a73a514`）

## 手順

### 1. 総量と単位を決める
- 複数ファイル: `--total <ファイル数> --unit files`。1 件終わるごとに `--inc 1` する（既定はこれ）
- 1 つの大きなファイル: `--total <バイト数> --unit bytes`。総量は Content-Length で取る。リダイレクトがあると値が複数出るので、最後の値を使う（`curl -sIL "$url" | tr -d '\r' | awk 'tolower($1)=="content-length:"{n=$2} END{print n}'`）。取れなければ `--total` を省略し、分かった時点で `update --total N` する
- 総量が事前に分からない作業も `--total` を省略して登録する（ポップアップにはバーの代わりに「7 items（総量不明）」のように数だけが出る）

### 2. 作業スクリプトを書く
作業の本体はスクリプトファイルにして、scratchpad など作業用のディレクトリに置く。id は第 1 引数で受け取る。

```sh
#!/bin/sh
# 使い方: download.sh <id> <保存先> <URL リストのファイル>
id=$1 dest=$2 list=$3
trap 'progctl finish "$id" --status fail --message "中断"; exit 1' INT TERM
mkdir -p "$dest"
failed=0
while IFS= read -r url; do
    [ -n "$url" ] || continue
    name=${url##*/}
    if curl -fsSL --retry 3 -o "$dest/$name" "$url" < /dev/null; then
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

- **どの経路で終わっても必ず `finish` する。** 中断に備えて trap を入れる。trap のハンドラは最後に `exit` する（しないと、ハンドラの後もループが続き、終わった記録への `update` / `finish` がエラーになる）。finish されない作業は、プロセスが消えて stale になるまで Waybar に残る
- ループの中のコマンドには `< /dev/null` を付ける。ffmpeg や ssh などは stdin を読むので、付けないと URL リストの残りを読んでしまい、件数が狂う
- 失敗した件も `--inc 1` で数え、バーが 100% に届くようにする。失敗の有無は finish の `--status` で表す
- `--message` には今処理しているファイル名など、短い文字列を入れる（Waybar から開くポップアップに出る）
- Python のスクリプト（`ThreadPoolExecutor` で銘柄ごとに取る、API をページ送りする など）も、id を引数で受け取り、1 件ごとに `progctl update` を呼ぶ。1 件の失敗で全体を止めず、失敗も数えて続ける。例外や中断でも必ず finish する。

  ```python
  import signal, subprocess, sys
  from concurrent.futures import ThreadPoolExecutor

  task_id = sys.argv[1]  # 手順 3 で出した id

  def progctl(*args: str) -> None:
      subprocess.run(["progctl", *args], check=False)

  def fetch_one(item):
      try:
          return fetch(item), None  # fetch は 1 件を処理して名前を返す
      except Exception as e:
          return str(item), e

  # SIGTERM を SystemExit に変え、except で finish できるようにする
  signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
  failed = 0
  try:
      with ThreadPoolExecutor(8) as ex:
          for name, err in ex.map(fetch_one, items):
              failed += err is not None
              progctl("update", task_id, "--inc", "1",
                      "--message", f"失敗: {name}" if err else name)
  except BaseException as e:  # KeyboardInterrupt / SystemExit も含める
      progctl("finish", task_id, "--status", "fail",
              "--message", f"{type(e).__name__}: {e}"[:80])
      raise
  if failed:
      progctl("finish", task_id, "--status", "fail", "--message", f"{failed} 件失敗")
  else:
      progctl("finish", task_id, "--message", "完了")
  ```

- バイト単位で進める場合は、ダウンロードと並行してファイルサイズを数秒おきに `update --done <サイズ>` するループを回し、ダウンロードが終わったら止める。update のたびに Waybar が再描画されるので、間隔は 2 秒以上空ける

### 3. 登録して起動する
```sh
id=$(progctl start --label "<ユーザーに分かる短い説明>" --total 12 --unit files \
    --note "<何のための作業か、誰の依頼か>
script: /path/to/download.sh
log: /path/to/download.log")
nohup sh /path/to/download.sh "$id" "$dest" /path/to/urls.txt > /path/to/download.log 2>&1 &
progctl update "$id" --pid $!
echo "$id"
```

- Python のスクリプトは `nohup uv run python -u /path/to/fetch.py "$id" > /path/to/fetch.log 2>&1 &` のように起動する。システムの python は使わない。`-u` を付けないと出力がバッファリングされ、ログがすぐに書かれない
- **シェル変数は次の Bash ツールの呼び出しに引き継がれない。** `echo` で出した id を覚えておき、以降のコマンドには id をそのまま書く
- **`--pid` は必ず設定する。** 設定しないと、スクリプトが落ちても stale にならず、`wait` が戻らない。スクリプトがすぐ終わって先に finish していると `--pid` の設定はエラー（終了コード 1）になるが、無視してよい
- `--label` は Waybar から開くポップアップに出る。「ISO 3 件」「データセット 12 ファイル」のように、何の作業か分かる短い日本語にする
- **`--note` は必ず書く。** 後から別のセッションが `progctl get <id>` で、どこから何のために呼ばれた作業かを調べるためのメモ。1 行目に目的と依頼の文脈（プロジェクト名、ユーザーの依頼の要約、サブエージェントなら親の作業）、続けてスクリプトとログのパス、保存先を書く。複数行でよい。`get` にしか出ないので、Waybar のポップアップには出ない。`start` を実行した作業ディレクトリ（`cwd`）は自動で記録される
- 途中で分かったことを残すときは `progctl update <id> --note "<全文>"` で置き換える（追記ではないので、元のメモも含めて書く）。finish の後は書けない
- ログはファイルに残し、失敗したときに読めるようにする

### 4. 完了を待つ
Bash ツールを `run_in_background` で使い、`progctl wait` を 1 回だけ呼ぶ。ポーリングのループを自分で書いたり、Monitor を使ったりしない。

```sh
progctl wait 9a73a514 --timeout 6h   # 手順 3 で出した id をそのまま書く
```

- `--timeout` は見込みの所要時間に余裕を持たせた値にし、Bash ツールの `timeout` もそれより長くする（上限は `BASH_MAX_TIMEOUT_MS` の 24 時間）
- 待っている間は他の作業を続けてよい。wait が終わると Bash ツールの完了通知が届く

| 終了コード | 意味 | 次にすること |
|---|---|---|
| 0 | ok | 結果を確かめて報告する |
| 4 | fail | ログを読み、失敗した件と原因を報告する |
| 5 | stale | スクリプトが finish せずに落ちた。ログを読んで原因を調べ、`progctl finish <id> --status fail --message "<原因>"` で閉じる（閉じないと Waybar に stale の警告が残り続ける） |
| 6 | timeout | まだ running。`progctl get <id>` で進み具合を見て、もう一度 wait するかユーザーに相談する |
| 3 | id が存在しない | 誰かが記録を消した。ログと保存先を見て状況を確かめる |

### 5. 報告する
`task:<id>`、保存先、件数、失敗した件（あれば）を報告する。起動した時点でも、`task:<id>` と label を伝えておく。記録は残しておく（Waybar には running と stale しか出ないので、ok / fail は表示の邪魔にならない）。

## 進み具合を聞かれたとき
`progctl list` で実行中の作業を、`progctl get <id>` で 1 件を確認して答える。別のセッションが起動した作業も見える。

## `task:<id>` について聞かれたとき
「task:9a73a514 って何？」「どこから呼ばれてる？」のように `task:<id>` を聞かれたら、それは progctl の id。他の仕組み（スケジュールされたタスクやサブエージェントの id など）を調べる前に、まず `progctl get <id>` を実行する。

```sh
progctl get 9a73a514
# 9a73a514  running  8/17 files (47.1%, ETA 1m51s)  データセット 17 ファイル  a.zip
#   cwd: /path/to/where/start/was/run
#   note: <目的と依頼の文脈>
#         script: /path/to/download.sh
#         log: /path/to/download.log
```

- `cwd` と `note` から、呼び出し元のプロジェクト・セッションと目的を答える。足りなければ、`note` にあるスクリプトとログを読む
- `note` がない記録（`--note` なしで登録されたもの）は、`cwd` と label を手がかりにする
- 終了コード 3（id が存在しない）なら、記録が消されたか、progctl の id ではない。そのときに他の仕組みを調べる

## 注意
- 他のセッションやユーザーの作業の記録を `update` / `finish` / `clean` しない。`clean` はユーザーに頼まれたときだけ実行する
- テストや動作確認で progctl を呼ぶときは `PROGCTL_NO_HOOKS=1` を付け、作った記録は最後に finish しておく。付けないと、本物の Waybar が反応する
