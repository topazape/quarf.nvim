# quarf.nvim

[English](README.md) | 日本語

Neovim で Quarto 2 の文書を編集し、`.qmd` ファイルを開いたまま R セルを実行できます。

- ラベル付きのセルを挿入、分割、結合し、ラベルやコードの先頭行から移動先を選べます。
- 選択範囲やセルを実行し、同じ R セッションのオブジェクト、出力、プロットを確認できます。
- 数式を確認しながら執筆し、保存した文書を `q2` でレンダリング、プレビューできます。

## 必要な環境

セルの編集と移動には Neovim 0.12 以降とファイルタイプ `quarto` が必要です。使う機能に合わせて以下を追加してください。

- **R の対話実行** — R と [arf CLI](https://github.com/eitsupi/arf) 0.7.1 以降をインストールし、`PATH` を通します。セッションを管理する [arf.nvim](https://github.com/topazape/arf.nvim) は `run_ranges()` の送信前検証に対応した版を使います。
- **プロット表示** — [Snacks](https://github.com/folke/snacks.nvim) の画像機能を有効にし、ImageMagick と、Kitty や Ghostty などのインライン画像対応端末を使います。
- **数式プレビュー** — Typst、`arf.image` 対応の arf.nvim、Snacks の画像機能、対応端末が必要です。使わない場合は `math = false` で無効にできます。
- **レンダリングとプレビュー** — Quarto 2 CLI（`q2`）を使います。R セルを含む文書では、`q2` が使う R のライブラリに `knitr` と `rmarkdown` をインストールしてください。
- **セルオプションの補完** — 候補を表示するには [blink.cmp](https://github.com/saghen/blink.cmp) を導入します。

## インストール

[lazy.nvim](https://github.com/folke/lazy.nvim) に以下のプラグイン設定を追加します。これで Neovim プラグインが入ります。外部ツールは別途インストールしてください。

以下の `keys` は任意の設定例です。すべてのキーに共通の接頭辞 `<LocalLeader>q` を使います。`<LocalLeader>` の既定値は `\` です。`keys` を省略するとキーマップは設定されません。

```lua
return {
  "topazape/quarf.nvim",
  ft = "quarto",
  dependencies = {
    { "topazape/arf.nvim", opts = {} },
    { "folke/snacks.nvim", opts = { image = { enabled = true } } },
  },
  opts = {},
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
}
```

## 最初のセルを実行する

`.qmd` ファイルを開き、次のセルを貼り付けます。

````markdown
```{r}
#| label: example
x <- c(2, 4, 6)
mean(x)
```
````

1. `mean(x)` の行で `\qr`（`:QuarfRun`）を押すと、結果に `4` が表示されます。Visual モードでも `\qr` で選択行を実行できます。
2. `x` にカーソルを合わせて `\qK`（`:QuarfSummary`）を押すと、オブジェクトの要約を確認できます。
3. `\qa`（`:QuarfInsertCell`）でラベル付きのセルを追加し、挿入モードで入力を始められます。
4. ファイルを保存して `\qp`（`:QuarfPreview`）でプレビューを開きます。終了するには `\qP`（`:QuarfStop`）を押します。

## コマンド

コマンドは Quarto バッファ内で使えます。詳しい仕様は `:help quarf` を参照してください。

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
- `:QuarfPreview` はライブプレビューを起動します。`:QuarfLog` は直近のログを開きます。
- `:QuarfStop` は実行中の `q2` を停止します。R セッションは維持されます。

## 設定

以下は既定値です。変更する項目だけを lazy.nvim の `opts` に指定するか、`require("quarf").setup()` にテーブルを渡します。

```lua
opts = {
  cmd = "q2",
  cell = { label = "cell-%03d", style = "classic" },
  inline = { border = "none" },
  completion = { enabled = true },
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

## ライセンス

[MIT](LICENSE)
