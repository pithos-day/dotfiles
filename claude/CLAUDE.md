# 日本語の書き方
- 日本語の技術文書で定着しているカタカナ語や英語は、そのまま使い、直訳しない。
  - 例: エッジケース（×端のケース）、フォールバック（×代替手段への後退）、
    リトライ（×再試行する処理）、キャッシュ、スループット、デッドロック、レースコンディション
- 迷ったら、日本語の技術記事や公式ドキュメントで普通に使われる表記を選ぶ。

# リポジトリ管理
- Git リポジトリは ghq で管理している（ghq root: `~/ghq`、配置は `~/ghq/<host>/<owner>/<repo>`）。
- リポジトリを clone するときは `git clone` ではなく `ghq get <url>` を使う。
- ローカルのリポジトリを探すときは `ghq list` / `ghq list -p <keyword>` を使う。

# リンクの書き方
- URL は空白か行末までがリンクとして認識される。直後には半角スペースか改行を置き、括弧・句読点・説明などの文字を続けない。説明を付けるときは Markdown リンク `[説明](URL)` を使う。
- ファイルパスは素のままではリンクにならない。必ずバッククォート（`` `path:行番号` ``）か Markdown リンク（`[表示名](path:行番号)`）で囲む。
- パスに付けてよいのは `:行番号` か `:行番号:列番号` だけ。`:10-20` のような行範囲を付けるとリンクが壊れるので、開始行だけを書き、範囲は本文で補足する。
  - 例: `/example/src/example.js:10` の 10〜20 行目で…

# Python
- Python のバージョンとパッケージは uv で管理する。pip / pip install / python -m venv / pipx は使わない。
  - プロジェクトの依存: `uv add <pkg>`（開発用は `uv add --dev`）、実行は `uv run ...`
  - 単発のスクリプト: `uv run --with <pkg> script.py`、または PEP 723 のインラインメタデータを書く
  - CLI ツール: `uv tool install <pkg>` / 一時的に使うなら `uvx <cmd>`
  - Python 本体: `uv python install <version>`
- システムの /usr/bin/python3 は xbps のツール用なので、パッケージを入れない。

# JavaScript / TypeScript
- パッケージ管理と実行は pnpm に統一する。npm / npx / yarn / bun は使わない。
  - 依存の追加: `pnpm add <pkg>`（開発用は `pnpm add -D`）、インストールは `pnpm install`
  - スクリプトの実行: `pnpm run <script>` / `pnpm <script>`
  - 一時的にコマンドを使う: `pnpm dlx <cmd>`（npx の代わり）
  - グローバルに入れる: `pnpm add -g <pkg>`
- 他人のリポジトリで別の lockfile（package-lock.json / yarn.lock / bun.lock）が既にある場合は、そのリポジトリのツールに従い、勝手に pnpm へ移行しない。

# ブラウザ操作
- ブラウザ操作を頼まれたときは `claude-browser` スキルに従う（組み込みのブラウザ系スキルより優先）。

# 時間のかかる処理
- 数分以上かかる処理をバックグラウンド（`run_in_background` / `nohup`）で起動するときは、依頼の言い方に関係なく `progctl` スキルに従い、進捗を Waybar に出す。調査や開発の途中で自分の判断で始めるデータ取得も含む。

# Git
- コミットするときは、リポジトリのルール（CLAUDE.md、CONTRIBUTING.md など）でブランチ運用が決まっていない限り、デフォルトブランチ（main）に直接コミットする。作業用のブランチは作らない。
- push は依頼されたときだけ行う。
