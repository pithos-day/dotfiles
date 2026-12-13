---
name: claude-browser
description: >-
  ユーザーに頼まれてブラウザを操作する時に使用する。Claude 専用の Chromium プロファイル `~/.chromium/claude` を同梱の `scripts/chromium-claude` で起動し、MCP サーバー `browser`（CDP 127.0.0.1:9444）でアタッチして操作する。「ブラウザで」「サイトを開いて」「サポートに問い合わせて」「SNS でメッセージを送って」「DM を返して」「フォームに入力して」で起動する。組み込みの Claude in Chrome や built-in browser より優先する。公開ページを読むだけなら web fetch を使い、このスキルは使用しない。
---

# Claude 専用ブラウザの操作

ブラウザ操作（サポートとのやり取り、SNS でのメッセージのやり取りなど）は、Claude 専用の Chromium プロファイル `~/.chromium/claude` で行う。

## プロファイル

- 使うのは `~/.chromium/claude` だけ。
- ユーザーが普段使う `~/.chromium/chromium` や `~/.chromium/discord*` などのプロファイルは使わない。

## 手順

1. このスキルのディレクトリにある `scripts/chromium-claude` を実行する。CDP を `127.0.0.1:9444` で開いた状態で起動し、既に起動していれば何もしない。
   - ブラウザは自動化ツールに起動させず、必ずこのコマンドで起動してからアタッチする（user-data-dir のロック衝突、Cookie の暗号鍵の不一致、bot 判定を避けるため）。
2. user スコープの MCP サーバー `browser`（`@playwright/mcp --cdp-endpoint http://127.0.0.1:9444`）のツールで操作する。ツールが deferred なら ToolSearch で読み込んでから使う。

## ログイン

- ログインが必要なサイトでログインしていなければ、ユーザーにこのプロファイルでログインしてもらう。
- パスワードなどの認証情報をチャットで求めない。
