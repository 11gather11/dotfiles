# 比較して決めたこと

`compare-dotfiles` の手順2で読む。ここに載っているものは提案し直さない。相手が方式を変えた、
またはこちらの前提が変わったときだけ、「記録ではこうだが」と添えて再提示する。

書き方は1行1件。**何を・いつ・なぜ**。

## 採らないと決めたもの

- **atuin**（2026-09-16）— 5/19 が採用。シェル履歴の検索と同期。今の困りごとに当たらない
- **jujutsu (jj)**（2026-09-16）— 3/19 が採用。git 互換の VCS。乗り換える理由が今はない
- **herdr の tmux 風キーバインド一式**（2026-09-16、Mic92）— 既定のままで困っていない
- **ccusage / ccstatusline**（2026-09-16）— statusline は自作の Nushell 版を使う。表示項目も配色も
  こちらで決めたいため
- **`sed`/`awk` を hook で禁止する**（2026-09-16、lambdalisue）— `tools.md` の推奨で足りている
- **`git-wt` / `git-wtpr` skill**（2026-09-17）— worktrunk（`wt`）を使っているので、持っていない
  CLI の手順書になる。`agents/shared/git-worktrees.md` が既に `wt` を指示している
- **herdr-app から T3 Code への全面移行**（2026-12-03）— ryoppippi に合わせて試したが、日常は herdr-app の
  まま。決め手は自分で拡張できること: herdr-app は mod で画面を足せるが、T3 Code にアプリ自体を拡張する
  仕組みは無い（issue は両方で見られる）。半分ずつ使うのはやめて、移るなら全部。T3 まわり（cask、設定、
  pf、Tailscale Serve、共通スクリプト、`t3-delegate`）は、T3 を開かない限り何もしないので入れたまま残す。
  考え直すのは、T3 Code にアプリ自体を拡張する仕組みが入ったとき、または iPhone から見たり頼んだり
  できないことに困るようになったとき。そのとき要るもの: `queue.nu`・`spec.nu`・同時実行の上限を T3 の子
  スレッドとつなぐ、PR ゲートで `mcp__t3-code__pull_request_create` もふさぐ、T3 が起動する Claude で
  フックが動くか確かめる（custom home だと user の設定源を外す箇所がある）、子の許可プロンプトは
  すべて人に来る

## 意図的に違うもの

- **Codex のモデル**（2026-09-17、2026-11-06 訂正）— こちらは `gpt-6.1-sol` + `medium`。ryoppippi は
  luna を既定にし、sol high が指揮して luna max のサブエージェントが実装する。土台を上げ、深さは
  `/model` で足す方針。理由は `codex.nix` のコメント
- **設定ファイルの書き方**（2026-09-16、2026-11-06 訂正）— Codex と Claude Code を、共通の Nushell
  スクリプトで「宣言したキーだけマージ」（grok はもう無い）。ryoppippi は Codex だけ同じ方式
- **skill の構成**（2026-09-16）— レビューは `codex-review` 1本と PR ゲートの組み合わせ。
  lambdalisue のような `-loop` 変種や `pr-address` は持たない
- **flake の分割方針**（2026-09-17）— apps は `flake/apps.nix` 1枚、helpers は `nix/lib/` と
  modules の外。ryoppippi は `flake/apps/` と `flake/hosts/` に分け helpers を `modules/lib/` に置く
- **ビルドフラグ**（2026-09-17）— darwin でも `--print-build-logs --show-trace` を常時付けない。
  デバッグ時だけ付けるのは `claude/rules/nix.md` の決め事。ryoppippi も `bdd14a13` でやめ、差は消えた
- **Execution Safety を2ルールで持つ**（2026-09-18）— 向こうは1行に畳んでいる。こちらが分けている
  のは2つ目（外部への効果は1回ずつ承認が要る／1回の承認は次に及ばない）が効くから。理由は `81103a04`
- **`git-staging.md` の巻き込み禁止の理由**（2026-09-18）— 向こうは `codex.nix` を名指しするが、
  こちらは「公開リポジトリでは commit は publish」と書く。具体ファイル名を書かない方針と整合。
  flake の staging も「**新規**ファイルだけ必要、既存の編集は不要」とこちらが正確。理由は `f6192394`
- **`git-worktrees.md` は worktrunk 前提**（2026-09-18）— 向こうは全項目が `git-wt`/`git-wtpr` 前提。
  理由は `f707faaf`（半年で `git wt` 1回、`git wtpr` 0回。維持されていたが使われていなかった）
- **`codex/AGENTS.md` のシェルは Fish**（2026-09-18）— 向こうは Zsh。こちらに `programs.zsh` は無く、
  `rules/tools.md` も Fish 前提。ただし理由の記録は無いので、Zsh を整えるなら再検討の余地あり
- **Codex の Browser プラグインは宣言できていない**（2026-09-18）— Browser Automation 節は採用済み。
  ただし `codex.nix` が宣言しているのは `plugins."github@openai-curated"` だけで、Browser は
  **Desktop アプリ側で手動インストールしたもの**。ryoppippi も同じ状態（向こうの宣言も github 1つ）。
  つまり両方とも「指示文は Browser を前提にしているが、構成には現れない」。宣言する方法が分かれば埋めたい
- **コミット本文に詳細を書く一文**（2026-09-18）— 向こうは「commit message に書け」だけ。こちらは
  「what changed and why を書く」まで残す。他にそれを求める場所が無いため
- **`skill-creator` の模範として挙げる skill**（2026-09-18）— 向こうは `vitest-testing` を2か所で
  挙げるが、その skill に `Key Files` 節も `references/` も**向こうでも**存在しない。こちらは
  実在する `codex-review` と `tdd` を指す。行数や本数は書かない（同じ腐り方をするため）。
  上流に伝えれば差分は消える

- **PR ゲートを残す**（2026-12-03）— 上流は `0aa50d8c` で外した。理由は、印が skill の読み込みで付いたことと、
  `/tmp` の1ファイルを全セッションで共有したこと、PR は開いた後にレビュー bot が見ること。こちらは
  レビュー完了時にコミット単位で記録し、flake check でテストしている。レビュー bot は無く、issue-harness の
  `queue.nu` は CI が通れば自動でマージするので、ゲートが自動マージ前の唯一の別ベンダーのレビューになっている

## 採ったもの

2026-11-06 の比較で出た提案 A〜H はすべて採った。

- **git hook の switch を main 限定**（A）— `8ef5b706`。hook は全 worktree で共有され、
  worker の commit がマージ前の構成を適用していた
- **zsh の `NO_EQUALS`、`fish -lc` をやめる、`cd &&` をやめる**（C）— `2d0203f4`。Codex は `zsh -lc`
- **調べものは自分の native subagent へ**（B）— `aab3f38f`。`codex exec` 経由だと普通の調べものでも
  Codex が起動していた。ask-codex は別ベンダーの意見を聞く用途に絞った
- **worktree の subagent には1回1コマンド**（D）— `2d0203f4`
- **comma の非対話ラッパー**（E）— `75dc7e78`。こちらでも `, hello` が "Failed to open tty" で止まっていた
- **skill を上流に寄せる**（F）— tdd、vitest、fix-ci、merge-main、create-pr、commit、nushell、
  react-server-components。改名は address-pr-review、typescript、vitest、useeffect、japanese-summary、
  edit-skills（skill-creator と skill-maintenance を統合）。council と create-commits-and-push は削除
- **How to Work 節と description の型**（G）— `65fd3123`、`fada853f`。How to Work は `agents/shared/` の断片
- **nix.md を Codex にも配る**（H）— `agents/shared/nix.md`

2026-12-03 の比較で出た提案 1〜8 もすべて採った（12-01 の提案のうち残っていたものを含む）。

- **画面のスリープを強制する**（1）— `df9e4e89`。Raycast の Caffeinate が残した `caffeinate -dmi` が丸1日
  画面を点けていた。期限つきの caffeinate を例外にする案は、ユーザーが Caffeinate を使わずに様子を見るので入れていない
- **skill の中身を上流に寄せる**（2）— `dae12b9f`。tdd の Red、create-pr（既存 PR、本文の書き出し、REST）、
  review-loop（レビュー役に届かなければ止まる）、t3-delegate。tstack 由来の attribution と babysit-pr は入れない
- **頼まれなくても行う操作をトリガーにする**（3）— `c9303492`
- **常時読み込みの指示**（4）— `2171eddb`。同名 skill はリポジトリ側を優先、review-loop への言及、
  ghq clone の fetch と `-C`、README を先に読む、skill は決定と境界だけ（edit-skills 側に置いた）
- **こちらの記述の誤り**（5）— `ab7a60cd`。ask-codex の「調べものを codex exec へ」の節は判断 B と矛盾していたので削除
- **report-upstream-bug**（6）— `49207983`。repo の置き場はユーザーのアカウント、仕事の情報も入れない
- **git hook を Nushell 1本に**（7）— `f5ba52ac`。退避して整形して戻す作りが、整形されたステージ済みファイルと
  衝突して conflict marker を commit していた。退避をやめ、ステージ済みのパスだけ整形する。上流の hook は
  まだ退避を戻す作りなので、同じ衝突が起こりうる
- **fish の実行時キャッシュをやめる**（7）— `3d28be0d`。conf.d を Nix で生成。starship は `--print-full-init`
- **flake input を first-parent で選ぶ**（7）— `8de482e5`。下げ止めは compare API の ahead で判定
- **Nushell のテストを flake check で**（7）— `ee0bae8b`
- **言語**（8）— `03f3f3f8`。上流の「コードまわりは英語」ではなく、リポジトリの既存の言語に合わせる
  （プロジェクトによって違うため）
- **12-01 の提案1（gitleaks）は誤り**だった。8 月から treefmt 経由で pre-commit に入っている（`nix/flake/treefmt.nix`）
- 任意のまま見送り: clean-storage の `model: haiku`、web-fetch の `ax` と YouTube のローカル文字起こし

- **code-comments の既定を上流に寄せた**（2026-12-03、`2026-11-06` の「寄せない」を撤回）— 既定は書かない、
  JSDoc は公開 API だけ、行ごとのコメントの規則は削除。加えて、外部の事情と目的はコメントに残し、自分たちの
  不変条件は安くできるならテスト・型・lint にしてコメントを消す（pstack の no-comments の encode-then-delete
  から、迷ったら消す部分を除いたもの）。決める前に、文脈を持たないサブエージェントに3つの立場を比べさせ、
  このリポジトリのコメント12件に当てはめた結果を見て決めた。エージェントは編集前に git log を自分から読まない
  ので、外の事情はコメントにしか置けない
- **実装の委譲を上流に寄せた**（2026-12-03、2026-11-06 の「repo の編集はすべてここ」を撤回）— 指示を書くほうが
  安ければ、計画と分割はここで行い、よく決まった1ステップを自己完結した指示（ファイル、意図する変更、確かめ方）で
  サブエージェントか子スレッドに渡し、差分を確かめる。モデルは作業に合わせて選ぶ。ユーザーが開発手法を
  ryoppippi に寄せると決めたため。名前は ask-codex のまま

## 採ったが、こちらの部分を残したもの

- **`ask-codex` の名前**（2026-11-06、2026-12-03 訂正）— 上流は `ask-other-agent` に改名し、Grok・Cursor・T3
  まで扱うよう一般化した。こちらの中身は Codex 専用なので名前を残す。`codex-review` は 2026-12-01 に
  上流と同じ `review-loop` に置き換えた（`820612bc`）。PR ゲート（`codex-review-gate.sh`、checks.nix）への
  つなぎ込みはこちら固有
- **react-server-components の Next.js のリンク**（2026-11-06）— 上流版は古いリンクに戻っていた。`69174cd5` の修正を維持
- **create-pr の stacked PR**（2026-11-06）— 一度は gh-stack が無いので落としたが、同じ日に gh-stack の
  拡張機能と skill を入れて戻した。上流と同じ形
- **japanese-summary のトリガー**（2026-11-06）— 上流は「in japanese」で発火する。常に日本語で話すこちらでは
  発火しないので、要約全般と引き継ぎのトリガーを残した（`5f1e97fa`）
- **missing-tools の順番**（2026-11-06）— 上流は comma を先にしたが、direnv を先にする理由は `105b6bb6` にある
- **edit-skills の「In This Repository」**（2026-11-06）— 上流の `metadata.agents` と `agents/AGENTS.md` は
  こちらに無い。shared 断片は claude/CLAUDE.md と codex.nix で繋ぐ

## こちらが先行しているもの

- **herdr**（2026-09-16）— 19リポジトリ中、実運用は Mic92 のみ。worktrunk との連携 hook はこちらだけ
- **worktrunk**（2026-09-16）— 採用は kclejeune のみ。herdr の workspace と繋ぐ hook はこちらだけ
- **hunk**（2026-09-17 訂正）— 採用は ryoppippi のみ（1/19）。ただし `home.packages` に置くだけで、
  git からも skill からも呼んでいない。こちらはテーマを合わせ、`hunk-review` skill を配るところまで
  やっている（herdr プラグインの `herdr-hunk-diff` は 2026-09-18 に外した）。
  前回「採用ゼロ」と書いたのは誤り
- **Neovim の Markdown プレビュー**（2026-09-16）— live-preview.nvim を herdr のブラウザペインに
  出す構成は、どのリポジトリにもない
