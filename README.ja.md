# quarf.nvim

Neovim で Quarto 2 の文書を書き、R セルを実行できます。[English](README.md)

## 導入

Neovim 0.12 以降、R、`arf`、[送信前検証に対応した arf.nvim](https://github.com/topazape/arf.nvim/pull/38)（`supports_range_validation`）、Quarto 2 の `q2` を使います。
R セルを含む文書のレンダリングには、q2 が使用する R に `knitr` と `rmarkdown` が必要です。
R で `install.packages(c("knitr", "rmarkdown"))` を実行すると導入できます。

lazy.nvim でローカルのチェックアウトを使う例です。

```lua
return {
  dir = vim.fn.expand("~/Develop/local/quarf.nvim"),
  ft = "quarto",
  dependencies = {
    { dir = vim.fn.expand("~/Develop/local/arf.nvim"), opts = {} },
    { "folke/snacks.nvim", opts = { image = { enabled = true } } },
  },
  opts = { cmd = "q2", math = true, delay = 350, inline = { border = "none" } },
}
```

チャンクの実行結果は既定で枠なしです。区切り線を入れる場合は `opts.inline = { border = "line" }` を設定します。`none`、`rounded`、`single`、`double` も指定できます。通常の R ファイルの表示には影響しません。

`.qmd` を開くとコマンドが有効になります。既定のキーマップはありません。

## セル操作と実行

`:QuarfInsertCell` は既定で `#| label: cell-001` を挿入し、次のコード行で Insert モードに入ります。ラベルは後から直接編集できます。

文書内の R セルから同じ形式のラベルを探し、最大番号に 1 を足します。`cell-999` の次は `cell-1000` です。lazy.nvim の `opts` で次のように設定できます。

- `cell = { label = "cell-%03d" }` で既定の 3 桁の連番を使います。
- `cell = { label = "fig-%02d" }` で `fig-01` から始めます。
- `cell = { label = false }` でラベルなしの空セルを挿入します。

- `:QuarfInsertCell` で現在の行またはセルの下に R セルを挿入します。空行は置き換えます。
- `:QuarfNextCell` と `:QuarfPrevCell` はオプションと先頭の空行を飛ばし、前後の R セルのコード先頭に移動します。空セルではオプションの後の空行に、空行がなければ開始フェンスに移動します。
- `:QuarfListCells` でラベルとコード先頭行の一覧から移動先を選べます。空セルやラベルのないセルも表示します。
- `:QuarfSplitCell` はコード領域のカーソル行の直前で分割します。元のオプションは前半に残し、後半には `cell.label` の設定に従ってラベルを付けます。
- `:QuarfMergeCell` は次の R セルを結合し、前半の設定を残して後半のラベルを削除します。セル間に空行以外がある場合や後半にラベル以外の設定がある場合は結合しません。
- `:QuarfDeleteCell` はセルと、削除に伴って余分になる空行を最大 1 行削除します。
- `:QuarfRun` で現在のセルを実行します。Visual 選択時は選択行のうち R セル内の行だけを実行します。
- `:QuarfRunNext` は実行要求が受理された場合のみ次のセルに移動します。
- `:QuarfRunAbove` は現在のセルより前、`:QuarfRunBelow` は現在のセルを含む後続、`:QuarfRunAll` は全セルを順に実行します。

閉じた `{r}` フェンスを対象にし、空のセルとコメントだけのセルは飛ばします。
一括実行では `#| eval: false` またはフェンスの単純な指定 `eval=FALSE` があるセルをスキップします。`:QuarfRun`、範囲選択、`:QuarfRunNext` では実行します。

送信直前に、対象が閉じた R セル内にあるか再確認します。待機中に実行範囲が無効になったり、一括実行の対象外になったりすると、その手前で停止します。本文の行の増減には追従します。
結果やプロットの表示、R セッションの管理は arf.nvim が行います。

## R の操作

Quarto バッファから次のコマンドで arf.nvim の機能を使えます。

- `:QuarfSummary` でカーソル下のオブジェクトの要約を表示し、`:QuarfObjects` で一覧から調べる対象を選びます。
- `:QuarfHelp` でカーソル下のトピックのヘルプを開きます。`:QuarfHelp stats::lm` のように直接指定することもできます。`:QuarfHelpSearch [検索語]` は検索語を省略すると入力を求めます。
- `:QuarfOutput` でカーソル位置の保存済み出力を開きます。`:QuarfCopyPlot` は全バッファを通じて最新の保存済みプロットをコピーします。
- `:QuarfClear` は現在のバッファの実行結果を消去します。R のオブジェクトは残ります。
- `:QuarfInterrupt` はセッションを維持したまま実行を中断し、後続の実行を取り消します。
- `:QuarfStopR` は自動起動した R セッションを終了し、全バッファの実行結果を消去します。外部セッションは停止しません。Render / Preview の停止には `:QuarfStop` を使います。

## チャンク設定の補完

[blink.cmp](https://github.com/saghen/blink.cmp) を導入済みなら、R チャンクの先頭で `#|` の後にスペースを入力すると候補が開きます。既存の補完キーをそのまま使えます。

- `#| fig-` で図の設定に絞り込めます。
- `#| echo: ` で `true`、`false`、`fenced` が候補になります。
- 設定済みの項目は同じチャンクの候補から除外します。説明と YAML の例は英語で表示します。

[Quarto と knitr の主な設定](https://quarto.org/docs/reference/cells/cells-knitr.html)を収録しています。任意の文字列や数値は直接入力してください。無効にする場合は `opts` に `completion = { enabled = false }` を指定します。

## 表示

R セルの上下にラベル付きの罫線を表示します。R の色分けには Neovim 標準の quarto 構文を利用します。
本文の Markdown 記号は残し、モード切替で装飾を変えません。フェンスを直接編集するときは `:QuarfToggle` で装飾を切り替えます。
アイコンには Nerd Font を推奨します。

配色はカラースキームの変更に追従します。テーマやユーザーが定義した以下のハイライトを優先します。

- `QuarfCell` は `DiagnosticInfo` の背景色を使います。専用の背景色がなければ、本文の背景に `DiagnosticInfo` の文字色を 5% 混ぜます。本文が透過ならセルも透過します。
- `QuarfBorder` は `FloatBorder`、`QuarfIcon` は `DiagnosticInfo` の文字色を使います。
- `QuarfLabel` と `QuarfHeading` は `Title`、`QuarfOption` は `Comment` にリンクします。

LaTeX はソースを残し、独立行の `$$ ... $$` は下に、`$ ... $` はカーソルを重ねたときにフロートで表示します。
数式には Pandoc 3、Typst、snacks.nvim とインライン画像対応端末が必要です。Pandoc は `opts.pandoc`、PATH、macOS の Positron 同梱版の順で探します。
Pandoc から Typst に変換できる数式が対象です。文書固有のマクロなどは反映されません。
`delay` は編集後の待ち時間（ミリ秒）です。`math = false` で無効化できます。

数式プレビューには [arf.image 対応の arf.nvim](https://github.com/topazape/arf.nvim/pull/39) が必要です。ブロック数式の表示上限は `math_size = { max_width = 100, max_height = 30 }` で設定できます。単位は画面上の桁数と行数です。R プロットの設定には影響しません。

変換に失敗すると、前回の画像を残し、閉じ区切りまたはインライン数式の行に **⚠ Outdated** と表示します。数式を修正するか、前回の内容に戻すと警告が消えます。初回の変換に失敗した場合は画像を表示しません。

## レンダリング

保存後に `:QuarfRender` を実行すると文書やプロジェクトの出力設定に従います。`:QuarfRender html` は今回だけ HTML を指定します。
`:QuarfPreview` でプレビューを起動し、`:QuarfLog` でログを開き、`:QuarfStop` で停止します。
同時に動かせる q2 プロセスは Neovim 全体で 1 つです。q2 の実行環境は対話用の arf セッションとは独立しています。
