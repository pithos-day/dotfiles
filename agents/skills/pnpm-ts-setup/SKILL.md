---
name: pnpm-ts-setup
description: >-
  pnpm + TypeScript のプロジェクトを新しく作り、開発ツール（Biome / husky + lint-staged / knip / 型チェック / 依存を同梱して配布する時は THIRD_PARTY_NOTICES.txt の生成）を入れながら、段階ごとにコミットする時に使用する。Astro / Starlight などの雛形の展開、既存リポジトリの設定に合わせたツール設定、段階ごとの検証とコミットまでを行う。「環境構築して」「プロジェクトを作って」「pnpm で始めたい」「Astro / Starlight で作りたい」「eslint や husky を入れて」「開発環境を整えて」で起動する。既存プロジェクトへの機能追加、依存の更新だけの依頼には使用しない。
---

# pnpm + TypeScript 環境構築

## 原則

1. **段階ごとにコミットする。** 1段階を入れて検証が通るたびに、`commit` スキルでコミットする。最後にまとめてコミットしない。
2. **各コミットの時点で、その段階までのツールが動く状態にする。** 後の段階の設定を先に入れない（特に husky の hook）。
3. **参照するリポジトリがあれば、その設定に合わせる。** ユーザーが「../xxx みたいに」と言ったら、そのリポジトリの `package.json`・設定ファイル・`.husky/`・`pnpm-workspace.yaml` を先に読む。
4. **ツール名は思い込まずに確認する。** 「eslint を入れて」と言われても、参照先が Biome なら Biome で揃えて、そのことを報告で明示する。

## Step 1: 事前確認

- 作業ディレクトリの `git status --short`、ブランチ、`git remote -v` を確認する
- `node -v` と `pnpm -v` を確認する
- 参照リポジトリがあれば設定を読み、次を控える
  - lint / format ツール（Biome か ESLint + Prettier か）とその設定
  - `packageManager` / `devEngines` / `engines`
  - `pnpm-workspace.yaml` の `allowBuilds` などのポリシー
  - lint-staged の対象拡張子と `.husky/pre-commit` の中身
  - `.gitignore`、`tsconfig.json` の `paths`
  - `scripts/generate-notices.ts` など THIRD_PARTY_NOTICES.txt の生成スクリプトと、それを呼ぶスクリプト・lint-staged・ビルド設定

## Step 2: 段階ごとに構築してコミットする

各段階で「入れる → 検証 → コミット」を行う。標準の順番は次のとおり。

| # | 段階 | 主なファイル | 検証 | コミット例 |
|---|------|--------------|------|------------|
| 1 | 雛形 | フレームワークのファイル一式、`package.json`、`pnpm-lock.yaml`、`pnpm-workspace.yaml` | `pnpm build` | `feat: Astro Starlight の雛形を追加` |
| 2 | Biome | `biome.json`、`lint` / `lint:fix` スクリプト | `pnpm lint` | `chore: lint と format 用に Biome を導入` |
| 3 | husky + lint-staged | `.husky/pre-commit`、`prepare` スクリプト、`lint-staged` 設定 | コミット時に hook が通ること | `chore: husky と lint-staged で pre-commit hook を追加` |
| 4 | knip | `knip.json`、`knip` スクリプト | `pnpm knip` | `chore: 未使用のファイルと依存を検出する knip を導入` |
| 5 | 型チェック | `check` スクリプト、`typescript` など | `pnpm check`（または `tsc --noEmit`） | `chore: 型チェック用に astro check を追加` |
| 6 | THIRD_PARTY_NOTICES.txt（依存を同梱して配布する時だけ） | `scripts/generate-notices.ts`、`scripts/notices.ts`、`THIRD_PARTY_NOTICES.txt`、`notices` / `notices:check` / `notices:audit` スクリプト | `pnpm notices:check` | `feat: THIRD_PARTY_NOTICES.txt の自動生成と配布物への同梱を追加` |

最後に全部のチェック（`check` / `lint` / `knip` / `build`、段階 6 を入れたら `notices:check` も）を流し、`git status --short` がクリーンであることを確認する。

### 1. 雛形

- フレームワークの CLI は、空でないディレクトリだと対話が入ったり失敗したりする。スクラッチパッドで生成してからコピーする
  - 例: `pnpm create astro@latest <name> --template starlight --no-install --no-git --skip-houston -y`
- 雛形の `README.md`、`.vscode/`、サンプル画像など不要なものは消す。言語設定やサイト名はこの段階で合わせる
- `package.json` に `description` / `author` / `license` / `repository` / `engines` / `packageManager` を参照リポジトリに合わせて書く
- `pnpm-workspace.yaml` の `allowBuilds` に、ビルドスクリプトが必要なパッケージ（`esbuild`、`sharp` など）を書いてから `pnpm install` する
- **この段階では `prepare: husky` を書かない。** 書くと `pnpm install` のたびに `core.hooksPath` が設定され、lint-staged がまだない状態で hook が動いてコミットが失敗する

### 2. Biome

- 参照リポジトリの `biome.json` をベースにし、`$schema` のバージョンをインストールしたものに合わせる
- `vcs.useIgnoreFile: true` で `.gitignore` の内容を除外対象にする
- `.astro` などのテンプレートファイルでは、未使用の import / 変数の警告を override でオフにする（frontmatter で使っていても検出されない）
- Biome は YAML も整形する。`pnpm lint:fix` を流してからコミットする
- `public/` の SVG は `noSvgWithoutTitle` に引っかかる。`<title>` を足すか、対象外にする

### 3. husky + lint-staged

- `pnpm add -D husky lint-staged` のあと、`prepare: husky` を追加して `pnpm prepare` を実行する
- `.husky/pre-commit` は `pnpm lint-staged` の1行にする
- lint-staged の対象には、Biome が扱う拡張子をすべて入れる（`js,jsx,ts,tsx,mjs,json,jsonc,astro,css,yaml,yml`）。コマンドは `biome check --write --no-errors-on-unmatched`
- この段階のコミットから hook を通す。hook を通すためにコミットを分け直すことはあっても、`--no-verify` は使わない

### 4. knip

- 最初は `project` だけを書いて流し、出てきた設定のヒント（不要な `entry` や `ignoreDependencies`）に従って減らす
- フレームワークのプラグインが entry を自動で見つけるので、手で entry を足すのは検出漏れがあった時だけにする

### 5. 型チェック

- Astro なら `@astrojs/check` と `typescript` を入れて `check: astro check` を追加する
- 入れたあと `pnpm peers check` で peer dependency の不整合を確認し、合わないものはバージョンを下げる

### 6. THIRD_PARTY_NOTICES.txt

配布物に含まれる依存のライセンス全文を `THIRD_PARTY_NOTICES.txt` にまとめ、依存が変わるたびに再生成する。

**依存のコードを配布物に含める時だけ入れる。** MIT / ISC / BSD などがライセンス表示を求めるのは、そのコードを再配布する時なので、含めないなら要らない。生成スクリプトと検査を保守する手間だけが残る。

- 入れる: Vite / Astro などでバンドルした成果物（Web サイト、配布するアプリ・CLI）を公開する、npm に公開するライブラリに依存のコードを同梱する、npm 依存以外のコードや素材を取り込んでいる
- 入れない: `private: true` で手元やリポジトリ内で動かすだけのスクリプト、配布物がデータだけ、npm ライブラリで依存を `dependencies` として宣言するだけ（利用者側で install される）
- 判断がつかなければユーザーに確認する。入れない時は、その理由を報告に書く

- 手本
  1. 参照リポジトリに生成スクリプト（`scripts/generate-notices.ts` など）があれば、それをコピーしてから合わせる
  2. なければ、このスキルの `assets/scripts/notices.ts` と `assets/scripts/generate-notices.ts` を `scripts/` にコピーする。ヘッダーのプロジェクト名は `package.json` の `name` から取るので書き換えは要らない。`generate-notices.ts` 冒頭の説明は、ライブラリか Web アプリかに合わせて片方だけ残す
- スクリプトの構成
  - `scripts/notices.ts`: `pnpm licenses list --json` の結果から、ライセンス全文（`LICENSE` / `COPYING`）と `NOTICE` を集めて整形する。配布できるライセンス（MIT / ISC / BSD / Apache-2.0 など）の allowlist 外や、ライセンスファイルが見つからない依存があれば例外にする
  - `scripts/generate-notices.ts`: 生成（引数なし）、`--check`（内容が最新か検証）、`--audit`（dev 依存も含めた一覧を表示）の3モード
  - `scripts/vendored-notices.ts`: npm 依存以外で取り込んだ素材（移植したコードや派生データ）がある時だけ作る。`NoticeEntry[]` を返す関数にして、出どころのコミットと `usage`、ライセンス全文を書く。`generate-notices.ts` のコメントアウトしてある import と呼び出しを戻す
- 収集するのは `--prod`（`dependencies` とその推移的依存）だけにする。devDependencies は配布されない。対象が 0 件だと pnpm は JSON ではなく案内文を出すので、空として扱う
- `package.json` のスクリプト
  - `notices: node scripts/generate-notices.ts`、`notices:check` は `--check`、`notices:audit` は `--audit` を付ける
  - `build` の先頭で `pnpm notices` を流し、`check` に `pnpm notices:check` を足す
- lint-staged に `"{package.json,pnpm-lock.yaml}": "node scripts/generate-notices.ts --check"` を足し、依存を変えたのに再生成し忘れたコミットを止める
- 配布物に同梱する
  - Vite / Astro などのアプリ: `generateBundle` で `LICENSE` と `THIRD_PARTY_NOTICES.txt` を `emitFile` する plugin を足す。`assets/emit-license-files.ts` をコピーして `plugins` に登録する
  - npm ライブラリ: `package.json` の `files` に `THIRD_PARTY_NOTICES.txt` を入れる
- `.ts` を node で直接実行するので、`engines.node` を `>=22.18.0` 以上にし、`scripts` を含む tsconfig で `allowImportingTsExtensions` と `erasableSyntaxOnly` を有効にする
- knip の `project` に `scripts/**/*.ts` を入れる。テストがあれば `notices.ts` の allowlist 判定と整形のテストも足す
- 生成したファイルは手で直さない。ヘッダーにも「`pnpm notices` で生成する」と書く

## Gotchas

- **TypeScript 7 は `@astrojs/check` / Volar の peer 範囲外。** `pnpm add -D typescript@^6` で固定する
- **`astro check` が `this.bridge.deleteEnv is not a function` で落ちる。** `@emnapi/runtime` 2.0 beta と `@emnapi/core` 1.x の組み合わせが原因。`pnpm-workspace.yaml` の `overrides` で `"@emnapi/runtime": ^1.11.3` に固定する。`astro check` は依存が読み込めないと「インストールしますか？」の対話で止まるので、`node -e "import('@astrojs/check')"` で直接読み込んでエラーを見る
- **Starlight 0.39 以降は、`autogenerate` に `label` を付けたサイドバーグループが使えない。** `{ label, items: [{ autogenerate: { directory } }] }` と書く
- **Starlight の sitemap は `site` がないと生成されない**（ビルドは通るが警告が出る）。公開 URL が決まっていなければ、報告で伝える
- **pnpm は、lockfile とずれた状態でスクリプトを実行すると自動で install する。** チェック中に `node_modules` が変わることがある
- **長時間止まるコマンドは `timeout` を付けて流す。** `astro check` の対話プロンプトや、前回の実行で残ったプロセスで止まることがある。`pkill -f` のパターンに自分のシェルのコマンドラインが一致すると、自分自身を殺すので注意する
- **後からコミットを分け直す場合**は、段階ごとに `package.json` を作り直し、`pnpm install --lockfile-only` で lockfile を作り直してからステージする。最後に最終版を戻して `pnpm install --frozen-lockfile` で確認する

## 報告

- 段階ごとのコミット一覧（`git log --oneline`）
- THIRD_PARTY_NOTICES.txt に載った依存の数と、allowlist 外で手動確認が必要になった依存（入れなかった時はその理由）
- 参照リポジトリと違う点、依頼と違うツールを選んだ点とその理由
- 入れた override やバージョン固定とその理由
- 残っている警告と、ユーザーが決めること（公開 URL など）
- push はしない
