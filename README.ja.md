# quarf.nvim

[English](README.md) | 日本語

Neovim で Quarto 文書（`.qmd`）の R セルを編集・実行し、結果をセルの下に表示します。

## 最初の R セルを実行する

**Neovim 0.12 以降**で R セルを実行するには、次のツールとプラグインを用意します。

- **外部ツール**　[R](https://cran.r-project.org/) と [arf CLI](https://github.com/eitsupi/arf#installation) 0.7.1 以降をインストールして `PATH` を通します。macOS で R が入っていれば、`brew install arf` で CLI を追加できます。
- **Neovim プラグイン**　以下の [lazy.nvim](https://github.com/folke/lazy.nvim) 設定で quarf.nvim と、R セッションを管理する [arf.nvim](https://github.com/topazape/arf.nvim) が入ります。

```lua
return {
  "topazape/quarf.nvim",
  version = "*",
  ft = "quarto",
  dependencies = {
    { "topazape/arf.nvim", version = "^1.4.4", opts = {} },
  },
  opts = { math = false },
}
```

1. Neovim を再起動し、`:edit demo.qmd` でファイルを開きます。
2. `:QuarfInsertCell` で R セルを挿入し、`mean(c(2, 4, 6))` と入力します。
3. `Esc` を押し、その行で `:QuarfRun` を実行します。セルの下に **`[1] 4`** と表示されれば成功です。

R の実行とテキスト表示に Quarto CLI や Typst は不要です。セルの編集と移動だけなら、上の設定から `dependencies` を省けます。R と arf CLI も不要です。

## 機能別の追加インストール

| 使いたい機能 | 追加するもの | 試し方 |
| --- | --- | --- |
| R プロットをセルの下に表示 | Snacks の画像機能、対応端末 | R セルで `plot(1:5)` を実行 |
| 数式を編集中にプレビュー | Snacks の画像機能、対応端末、[Typst CLI](https://github.com/typst/typst#installation) | 上の `math` を `true` に変更し、本文の `$x^2$` にカーソルを合わせる |
| 文書をレンダリング・プレビュー | [Quarto 2 CLI](https://github.com/quarto-dev/q2#installing)（`q2`）。R セルを含む場合は `rmarkdown` も必要 | 保存して `:QuarfRender` または `:QuarfPreview` |
| セルオプションを補完 | [blink.cmp](https://github.com/saghen/blink.cmp) | セル先頭で `#\| fig-` と入力 |

### プロットと数式を表示する

どちらの機能にも arf.nvim と、Kitty や Ghostty などの対応端末が必要です。上の `dependencies` にある arf.nvim の下に次の行を追加します。すでに [snacks.nvim](https://github.com/folke/snacks.nvim) を使っている場合は、既存の設定で `image` を有効にします。

```lua
{ "folke/snacks.nvim", opts = { image = { enabled = true } } },
```

### Typst で PDF を出力する

Quarto 2.0.56 で `format: typst` を使うには、Typst と Pandoc 3.13 以降が必要です。両方の実行ファイルを `PATH` に通すか、`QUARTO_TYPST` と `QUARTO_PANDOC` にそれぞれのパスを指定します。macOS では `brew install typst pandoc` で導入できます。

### R セルを含む文書を出力する

`q2` が使う R で `install.packages("rmarkdown")` を実行します。依存パッケージの `knitr`（1.44 以降が必要）も入ります。[Quarto 2 の R 環境設定](https://github.com/quarto-dev/q2/blob/main/docs/guides/authoring/knitr.qmd#installation)も参照してください。

rv を使う場合は、プロジェクトのライブラリに `rmarkdown` を用意してください。`:QuarfRender` と `:QuarfPreview` は文書から最も近い親の `rproject.toml` を探し、そこで `rv library` を実行します。取得したパスは `q2` の `R_LIBS` の先頭に追加します。文書のディレクトリで実行するため、相対パスは変わりません。ライブラリを取得できない場合は警告し、元の環境で続行します。

### うまく動かないとき

- コマンドが見つからない場合は、`.qmd` 内で `:set filetype?` が `filetype=quarto` を返すか確認します。
- R が起動しない場合は、Neovim 内で `:!R --version` と `:!arf --version` を確認します。

## コマンド

コマンドは Quarto バッファ内で使えます。詳しい仕様は `:help quarf` を参照してください。

### YAML ヘッダーを作成する

`:QuarfInsertYaml` で出力形式を選びます。`:QuarfInsertYaml html` や `:QuarfInsertYaml typst` のように形式を指定すると、その形式と共通設定を出力します。ほかの形式名も指定できます。複数の形式を残すには、引数なしで起動して **Keep configured formats** を選びます。

- `j` / `k` で説明を読み、`Enter` または `Space` で編集します。`x` で未指定に戻し、`r` で初期値を復元します。`Tab` で設定とプレビューを切り替えます。
- `v` で診断、`m` でプロジェクト設定を含む実効値を確認します。どちらも `q2 lsp` に未保存の文書を渡します。診断は任意で、挿入には `q2` は不要です。
- `i` で文書の先頭に挿入します。`q` または `Esc` でキャンセルします。既存の YAML ヘッダーは変更しません。
- `e` で YAML の直接編集に切り替えます。以降はフォームを使わずに編集し、ノーマルモードの `Ctrl-S` で挿入します。
- `date` は `today`、`now`、`last-modified` から選ぶか、固定日を `YYYY-MM-DD` で入力します。`date-format` は表示書式です。例として `iso` は `2026-12-04`、`YYYY年M月D日` は `2026年12月4日` と表示します。
- `lang` では言語名とコードを確認できます。省略するとプロジェクトの設定を継承し、そこにも指定がなければ英語（`en`）になります。`editor` は明示的に設定した場合だけ出力します。
- `execute` はレンダリング時の既定値です。例えば文書全体で `echo: false` にしても、R セルの先頭に `#| echo: true` と書けば、そのセルだけコードを表示できます。

lazy.nvim の `opts` または `setup()` に Quarto の設定をそのままの階層で指定できます。フォームにないキーや複数著者も保持します。下の例では共通の解像度を 400 dpi にし、HTML だけ 150 dpi に設定しています。

```lua
yaml = {
  defaults = {
    author = { name = "A. Smith", affiliation = "Data Lab" },
    date = "today",
    ["date-format"] = "iso",
    ["fig-dpi"] = 400,
    execute = { echo = false, warning = false },
    format = {
      html = { theme = "cosmo", ["fig-dpi"] = 150 },
      typst = { fontsize = "9pt", monofont = "Berkeley Mono" },
    },
  },
},
```

コメント、タグ、キーの順序を維持する場合は、`yaml.defaults` に YAML 文字列を渡して `:QuarfInsertYaml` を引数なしで実行します。

### セルの編集と移動

- `:QuarfInsertCell` は現在のセルまたは行の下にセルを挿入します。セル外の空行ではその行を置き換えます。
- `:QuarfNextCell` と `:QuarfPrevCell` はオプションと先頭の空行を飛ばし、前後のセルに移動します。空セルにも移動できます。
- `:QuarfListCells` はラベルとコード先頭行の一覧を開きます。ラベルのないセルや空セルも表示します。
- `:QuarfSplitCell` はコード領域のカーソル行の直前で分割します。元のオプションは前半に残し、後半には `cell.label` の設定を適用します。
- `:QuarfMergeCell` は次の R セルを結合し、後半のラベルを削除します。セル間に空行以外がある場合や、後半にラベル以外のオプションがある場合は結合しません。
- `:QuarfDeleteCell` はセルと、削除に伴って余分になる空行を最大 1 行削除します。
- `:QuarfToggle` で装飾と数式プレビューの表示を切り替えます。フェンスを直接編集するときは装飾を非表示にできます。

### R コードの実行

- `:QuarfRun` は現在のセルを実行します。Visual 選択や行範囲を指定した場合は、選択行のうち R セル内の行だけを実行します。
- `:QuarfRunNext` は arf が実行要求を受理したときだけ次のセルに移動します。
- `:QuarfRunAbove` は現在のセルより前、`:QuarfRunBelow` は現在のセルを含む後続、`:QuarfRunAll` は文書内の全セルを順に実行します。

閉じた R セルを対象とし、空セルとコメントだけのセルは飛ばします。一括実行では `#| eval: false` またはフェンスに単純な `eval=FALSE` の指定があるセルも飛ばします。`:QuarfRun`、範囲選択、`:QuarfRunNext` では実行します。

実行待ちの範囲を編集したり、セルが実行対象外になったりすると、その手前で一括実行を停止します。範囲外で行を追加・削除した場合は、移動後の行位置を追跡します。

### R のオブジェクト・結果・セッション

- `:QuarfSummary` でカーソル下のオブジェクトの要約を、`:QuarfObjects` でセッション内のオブジェクト一覧を表示します。
- `:QuarfHelp [トピック]` は `stats::lm` などの指定したトピック、またはカーソル下の名前のヘルプを開きます。`:QuarfHelpSearch [検索語]` は検索語を省略すると入力を求めます。
- `:QuarfOutput` はカーソル位置の保存済み出力を開きます。`:QuarfCopyPlot` は全バッファを通じて最新の保存済みプロットをコピーします。
- `:QuarfClear` は現在のバッファの結果を消去します。R のオブジェクトは残ります。
- `:QuarfInterrupt` はセッションを維持したまま実行を中断し、後続の実行を取り消します。
- `:QuarfStopR` は自動起動した R セッションを終了し、全バッファの結果を消去します。外部セッションには影響しません。

### レンダリングとプレビュー

先に文書を保存してください。Neovim 全体で同時に動かせる `q2` プロセスは 1 つです。対話用の R セッションとは独立して動作します。

- `:QuarfRender` は文書やプロジェクトの出力形式を使います。`:QuarfRender html` で今回だけ HTML を指定できます。
- `:QuarfPreview` はライブプレビューを起動します。`:QuarfLog` は直近のログを読み取り専用で開きます。
- `:QuarfStop` はrv ライブラリの検出を中止するか、実行中の `q2` を停止します。R セッションは維持されます。

## 設定

以下は既定値です。変更する項目だけを lazy.nvim の `opts` に指定するか、`require("quarf").setup()` にテーブルを渡します。

```lua
opts = {
  cmd = "q2",
  cell = { label = "cell-%03d", style = "classic" },
  inline = { border = "none" },
  completion = { enabled = true },
  yaml = { defaults = {} },
  math = true,
  delay = 350,
  math_size = { max_width = 100, max_height = 30 },
}
```

- `cell.style` で R セルと文書冒頭の YAML の装飾を選びます。`"classic"`（既定）は上下に罫線を引き、`"minimal"` は罫線を省いて全体に薄い背景色を付けます。どちらもセルのラベルや `YAML` を右寄せで表示します。
- `cell.label` は同じ形式の R セルラベルの最大番号に 1 を足します。既定では `cell-001` から始まり、`cell-999` の次は `cell-1000` です。`"fig-%02d"` で `fig-01` から始め、`false` で自動採番を無効にできます。
- `inline.border` は Quarto での R 出力の枠線を設定します。`"none"`、`"line"`、`"rounded"`、`"single"`、`"double"` から選べます。
- `cmd` は Quarto 2 の実行ファイルを指定します。

### セルオプションの補完

blink.cmp を導入し、閉じた R セルの先頭で `#|` の後にスペースを入力します。`#| fig-` でキーを絞り込み、`#| echo: ` で値の候補を表示できます。候補には例が付き、設定済みのキーは除外されます。`completion.enabled = false` で無効にできます。

### 数式プレビュー

ブロック数式は閉じる `$$` の下に表示します。`$x^2$` などのインライン数式はカーソルを合わせるとフロートで開きます。変換に失敗すると、前回の画像に **⚠ Outdated** の警告が付きます。修正するか元の式に戻すと警告が消えます。

`delay` は編集後の待ち時間（ミリ秒）です。`math_size` で R プロットとは別にブロック数式の表示上限を桁数と行数で指定します。

Typst CLI をインストールしてください（macOS では `brew install typst`）。LaTeX 数式の初回プレビュー時に Typst が [MiTeX 0.2.8](https://typst.app/universe/package/mitex/) を自動取得します。以降はキャッシュを使ってオフラインでも表示できます。

````markdown
$$
\bar{x} = \frac{1}{n}\sum_{i=1}^{n} x_i
$$

```{=typst}
$ bar(x) = 1/n sum_(i=1)^n x_i $
```
````

`{=typst}` ブロックには `#` を含まない `$...$` の数式を1つだけ書くと、閉じフェンスの下に表示されます。各数式は独立して描画され、文書内で定義したマクロは使えません。Raw Typst を PDF に含めるには `format: typst` を指定してください。HTML や LaTeX 経由の PDF には含まれません。

### ハイライトグループ

`QuarfCell`、`QuarfBorder`、`QuarfIcon`、`QuarfLabel`、`QuarfHeading`、`QuarfOption` をカラースキームで変更できます。既定の配色は `:help quarf-highlights` を参照してください。R アイコンには Nerd Font を推奨します。

## キーマップ（任意）

既定のキーマップはありません。以下の `keys` を冒頭の設定で `opts` と同じ階層に追加すると、`\qr` で実行、`\qa` でセルを挿入できます。`<LocalLeader>` の既定値は `\` です。

<details>
<summary>lazy.nvim 用のキーマップ例を表示</summary>

```lua
keys = {
  -- R execution and session
  { "<LocalLeader>qr", "<Cmd>QuarfRun<CR>", ft = "quarto", desc = "Run R cell" },
  { "<LocalLeader>qr", ":QuarfRun<CR>", mode = "x", ft = "quarto", desc = "Run selected lines" },
  { "<LocalLeader>qR", "<Cmd>QuarfRunAll<CR>", ft = "quarto", desc = "Run all R cells" },
  { "<LocalLeader>qs", "<Cmd>QuarfStopR<CR>", ft = "quarto", desc = "Stop R session" },
  { "<LocalLeader>qi", "<Cmd>QuarfInterrupt<CR>", ft = "quarto", desc = "Interrupt R" },

  -- Results and plots
  { "<LocalLeader>qy", "<Cmd>QuarfCopyPlot<CR>", ft = "quarto", desc = "Copy latest plot" },
  { "<LocalLeader>qc", "<Cmd>QuarfClear<CR>", ft = "quarto", desc = "Clear results" },
  { "<LocalLeader>qo", "<Cmd>QuarfOutput<CR>", ft = "quarto", desc = "Open saved output" },

  -- Inspection and help
  { "<LocalLeader>qK", "<Cmd>QuarfSummary<CR>", ft = "quarto", desc = "Inspect R object" },
  { "<LocalLeader>ql", "<Cmd>QuarfObjects<CR>", ft = "quarto", desc = "List R objects" },
  { "<LocalLeader>qh", "<Cmd>QuarfHelp<CR>", ft = "quarto", desc = "Open R help" },
  { "<LocalLeader>qH", "<Cmd>QuarfHelpSearch<CR>", ft = "quarto", desc = "Search R help" },

  -- Cell execution
  { "<LocalLeader>qn", "<Cmd>QuarfRunNext<CR>", ft = "quarto", desc = "Run cell and move to next" },
  { "<LocalLeader>qu", "<Cmd>QuarfRunAbove<CR>", ft = "quarto", desc = "Run cells above" },
  { "<LocalLeader>qb", "<Cmd>QuarfRunBelow<CR>", ft = "quarto", desc = "Run cells below" },

  -- Cell navigation
  { "<LocalLeader>qj", "<Cmd>QuarfNextCell<CR>", ft = "quarto", desc = "Next cell" },
  { "<LocalLeader>qk", "<Cmd>QuarfPrevCell<CR>", ft = "quarto", desc = "Previous cell" },
  { "<LocalLeader>qf", "<Cmd>QuarfListCells<CR>", ft = "quarto", desc = "List cells" },

  -- Cell editing
  { "<LocalLeader>qa", "<Cmd>QuarfInsertCell<CR>", ft = "quarto", desc = "Insert cell" },
  { "<LocalLeader>qd", "<Cmd>QuarfDeleteCell<CR>", ft = "quarto", desc = "Delete cell" },
  { "<LocalLeader>qS", "<Cmd>QuarfSplitCell<CR>", ft = "quarto", desc = "Split cell" },
  { "<LocalLeader>qm", "<Cmd>QuarfMergeCell<CR>", ft = "quarto", desc = "Merge cells" },

  -- Quarto
  { "<LocalLeader>qv", "<Cmd>QuarfRender<CR>", ft = "quarto", desc = "Render document" },
  { "<LocalLeader>qp", "<Cmd>QuarfPreview<CR>", ft = "quarto", desc = "Preview document" },
  { "<LocalLeader>qP", "<Cmd>QuarfStop<CR>", ft = "quarto", desc = "Stop Quarto process" },
  { "<LocalLeader>qL", "<Cmd>QuarfLog<CR>", ft = "quarto", desc = "Open Quarto log" },
  { "<LocalLeader>qt", "<Cmd>QuarfToggle<CR>", ft = "quarto", desc = "Toggle decorations" },
},
```

</details>

## ライセンス

[MIT](LICENSE)
