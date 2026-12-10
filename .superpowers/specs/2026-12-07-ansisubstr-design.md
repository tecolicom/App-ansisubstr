# ansisubstr 設計メモ

状態: 承認済み

## 目的

ANSI 端末シーケンスを含むテキストの各行に対して、Perl の `substr` と同じ
指定で、画面上の桁による切り出し・差し込み・置き換えを行う。

既存の道具との関係:

| 操作 | 既存の道具 |
|---|---|
| 桁の範囲を取り出す | ansicut |
| 桁の範囲を消す | ansicolrm |
| 桁を指定して差し込む | なし |
| 桁を指定して置き換える | なし（ansicolrm と差し込みの組み合わせ） |
| 行末から数えた桁 | なし |

標準のコマンドでは `awk '{print substr($0,1,4) "X" substr($0,7)}'` のように
組み立てるが、文字数で数えるので全角文字で桁がずれ、色のシーケンスも壊れる。

## コマンド

    ansisubstr [ options ] OFFSET [ LENGTH [ REPLACEMENT ] ]

- 標準入力だけを読む（colrm と同じ）。ファイル引数はとらない。
  引数が `substr` の引数とそのまま対応し、REPLACEMENT が数字や `-` で
  始まる文字列でも区別に迷わない。`-` で始まる REPLACEMENT は `--` の後に置く。
- REPLACEMENT がなければ、範囲の部分を出力する（切り出し）。
- REPLACEMENT があれば、範囲を置き換えた行を出力する（`substr` への代入）。
  LENGTH が 0 なら差し込みになる。

例:

    ansisubstr 4 0 X      4桁目に X を差し込む
    ansisubstr 4 2 X      4〜5桁目を X に置き換える
    ansisubstr 4 2 ''     4〜5桁目を消す
    ansisubstr -10        末尾の10桁を取り出す
    ansisubstr 0 -1       末尾の1桁を除いて取り出す

## 桁の指定（Perl の substr と同じ規則）

桁は 0 から数え、行の幅を W とする。

- OFFSET が負なら W + OFFSET。
- LENGTH を省略すると行末まで。負なら末尾の -LENGTH 桁を残す。
- 範囲の一部が行の外にあれば、行の中の部分だけを対象にする。
- 範囲全体が行の外にあれば「該当なし」。
  Perl と同じく、OFFSET == W で長さ 0 は該当あり（空の範囲、行末への差し込み）。

範囲の正規化は ansisubstr の中で行い、0 以上の OFFSET と LENGTH にしてから
`Text::ANSI::Fold` の `chops` で行を三つ（前・範囲・後ろ）に分ける。
`Text::ANSI::Fold::Util::ansi_substr` は使わない。負の LENGTH に対応して
おらず、範囲外の扱いも Perl と異なり（長さ 0 なら行の外でも末尾に付け足す、
OFFSET が W に等しい切り出しは undef）、全角文字を分けないため。
Text-ANSI-Fold-Util は変更しない。

## 該当なしのとき

| 場合 | 出力 |
|---|---|
| 切り出し | 空の行 |
| 置き換え | 元の行のまま |

`-p` / `--pad` を指定すると、OFFSET が行の外にあるとき、行末を空白で
埋めてその桁まで伸ばしてから処理する。指定の桁にラベルを置くような使い方のため。
負の OFFSET が行頭より前に出る場合は埋めない。

## 全角文字の途中の境界

境界が全角文字の途中に来たら、その文字を左半分と右半分に割る
（Text::ANSI::Fold の `splitwide`）。半分は `◖`（LEFT HALF BLACK CIRCLE）と
`◗`（RIGHT HALF BLACK CIRCLE）で表す。ansifold の `--splitwide` と同じ。

    入力 あいうえお（あ=0-1 い=2-3 う=4-5 え=6-7 お=8-9）
    ansisubstr 5 3 XYZ  →  あい◖XYZお
    ansisubstr 5 2      →  ◗◖
    ansisubstr 5 1 ''   →  あい◖えお

- 前・範囲・後ろの幅は指定した桁と常に一致する。範囲の外の文字の桁は動かず、
  後ろがずれるのは置き換える文字列の幅と範囲の幅の差だけ。
- 切り出しの結果の幅は LENGTH と常に一致する（行の中に収まる範囲で）。
- 半分の文字には元の色が付く。
- `◖` `◗` は East Asian Width が Neutral で、曖昧幅を 2 桁で表示する端末でも 1 桁。

文字を分けない動作（範囲にかかった文字を丸ごと含めるなど）は最初の版には入れない。

## 色と幅

- 色の扱いは `chops` に任せる。切り出した部分は閉じたシーケンスになり、
  置き換えた後ろでは元の色が復活する。
- 改行は処理の前に外し、出力で戻す。

## オプション

    -p, --pad              行が短ければ空白で埋める
    --splitwide=XY         全角文字の半分を表す文字（既定 ◖◗、1文字なら左右共通）
    -h, --help
    -v, --version

## 複数箇所の置き換え（2026-12-10 追加）

    ansisubstr OFFSET LENGTH REPLACEMENT [ OFFSET LENGTH REPLACEMENT ... ]

- 引数が 4 つ以上なら、3 つ組の繰り返しで、すべて置き換えとみなす。
  数が 3 の倍数でなければ使い方の誤り。削除は REPLACEMENT に `''` を与える。
- どの組の桁も元の行で数える。各行で範囲の始まりを求め、始まりの大きい順に
  適用するので、先に適用した置き換えが後の組の桁をずらさない。
- 始まりが同じ組は、書いた順に適用する（同じ桁への差し込みは後のものが前に
  来る）。その順序は利用者の責任。
- 行の外にある組はその組だけ無視する。

## 最初の版に入れないもの

- タブの展開、曖昧幅の文字の扱い
  （Text::ANSI::Fold に設定があるので、後からオプションで加えられる）
- 範囲の中だけを加工すること（`substr(...) =~ s///` に当たる）。
  例: `ansisubstr 10 20 -e 's/foo/bar/'`。将来の拡張として検討する。

## 配布物

- App-ansisubstr（Minilla、Module::Build::Tiny）。構成は App-ansised にならう。
- `lib/App/ansisubstr.pm`（Getopt::EX::Hashed）、`script/ansisubstr`（POD）。
- 依存: Text::ANSI::Fold、Getopt::EX::Hashed。
- `minil.toml` の `exclude_match` に `'^\.superpowers/'`。
- GitHub のリポジトリ作成と ANSI-Tools へのサブモジュール登録は、別途確認してから行う。
