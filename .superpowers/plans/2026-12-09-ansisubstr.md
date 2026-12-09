# ansisubstr Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 標準入力の各行に、Perl の substr と同じ指定で、画面の桁による切り出し・差し込み・置き換えを行うコマンド ansisubstr を作る。

**Architecture:** `App::ansisubstr` に、桁の範囲を Perl の規則で正規化する `range` と、1行を処理する `ansi_substr_line` を置く。行の分割は `Text::ANSI::Fold` の `chops`（`splitwide` 有効）で行う。CLI は `App::ansisubstr->new->run(@ARGV)`、`script/ansisubstr` が POD を持つ。

**Tech Stack:** Perl 5.14+, Text::ANSI::Fold, Getopt::EX::Hashed / Getopt::EX::Long, Minilla (Module::Build::Tiny)

**Spec:** `.superpowers/specs/2026-12-07-ansisubstr-design.md`

## Global Constraints

- 配布物名 App-ansisubstr、コマンド名 ansisubstr、`$VERSION = "0.01"`、`use v5.14`。
- 構成は `../App-ansised` にならう（`minil.toml`、`cpanfile`、`.gitignore`、`.github/workflows/test.yml`、`t/Runner.pm`、`t/Util.pm`）。
- `minil.toml` の `[FileGatherer] exclude_match = [ '^\.superpowers/' ]`。
- 標準入力だけを読む。ファイル引数はとらない。
- 半分の文字の既定は `\N{LEFT HALF BLACK CIRCLE}`（◖）と `\N{RIGHT HALF BLACK CIRCLE}`（◗）。
- Text-ANSI-Fold-Util は使わない・変更しない。
- コミットメッセージの末尾は `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` のみ（`Claude-Session:` 行は入れない）。
- 各タスクの終わりに `prove -l t` が全て通ること。

## Review Focus

1. 負の OFFSET（`ansisubstr -4`）がオプションと解釈されない（Task 3 でテスト）。
2. `-` で始まる REPLACEMENT は `--` の後に置けば通る（`ansisubstr 0 0 -- -x`）。`--` なしなら未知のオプションのエラー（Task 3）。
3. 最終行に改行がない入力は、改行なしのまま出力される（Task 3）。
4. 空行の入力で、置き換え `0 0 X` は `X`、切り出しは空行（Task 2）。
5. 不正な UTF-8 の行は警告を出してそのまま出力され、処理は続く（Task 3）。

---

### Task 1: 配布物の骨組みと range

**Files:**
- Create: `minil.toml`, `cpanfile`, `.gitignore`, `.github/workflows/test.yml`, `Changes`, `LICENSE`（App-ansised から写して名前を置換）
- Create: `lib/App/ansisubstr.pm`
- Test: `t/00_compile.t`, `t/01_range.t`

**Interfaces:**
- Produces: `App::ansisubstr::range($width, $offset, $length)` — `$length` は undef（行末まで）可。該当ありなら `($start, $len)`（ともに 0 以上、`$start + $len <= $width`）、該当なしなら空リスト。

- [ ] **Step 1: 失敗するテストを書く**

`t/01_range.t`: 幅 10 の ASCII 文字列 `"0123456789"` について、OFFSET -12..12、LENGTH undef と -12..12 の全組み合わせで、Perl の `substr` と比べる。

```perl
my $s = "0123456789";
for my $off (-12 .. 12) {
    for my $len (undef, -12 .. 12) {
        my $expect = do { no warnings; defined $len ? substr($s, $off, $len) : substr($s, $off) };
        my @r = App::ansisubstr::range(10, $off, $len);
        my $got = @r ? substr($s, $r[0], $r[1]) : undef;
        is $got, $expect, sprintf "range(10, %d, %s)", $off, $len // 'undef';
    }
}
```

`t/00_compile.t` は `use_ok 'App::ansisubstr'`。

- [ ] **Step 2: 失敗を確認** — `prove -l t` が `App::ansisubstr` 不在で失敗する。

- [ ] **Step 3: 実装** — 骨組みのファイルを作り、`range` を Perl の substr の規則で書く（OFFSET が負なら W を足す。LENGTH 省略は行末、負なら W + LENGTH を終点。範囲全体が行の外なら空リスト、一部なら行の中に詰める）。テストが Perl 本体と突き合わせるので、境界の判断はテストに従う。

- [ ] **Step 4: 通ることを確認** — `prove -l t` が PASS。

- [ ] **Step 5: コミット** — `Add App-ansisubstr skeleton and range`

### Task 2: ansi_substr_line

**Files:**
- Modify: `lib/App/ansisubstr.pm`
- Test: `t/02_line.t`

**Interfaces:**
- Consumes: `range`
- Produces: `App::ansisubstr::ansi_substr_line($text, $offset, $length, $replacement, %opt)` — `$text` は改行なしのデコード済み文字列。`$length`、`$replacement` は undef 可。`%opt` は `pad`（真なら OFFSET が 0 以上で行の幅より大きいとき、行末を空白で埋めて幅 OFFSET にしてから処理）、`lefthalf`、`righthalf`（既定 ◖ ◗）。戻り値は、該当ありなら REPLACEMENT がなければ範囲の部分、あれば置き換えた行全体。該当なしなら undef。

- [ ] **Step 1: 失敗するテストを書く**

`t/02_line.t`（`use utf8`、`L` = `"\N{LEFT HALF BLACK CIRCLE}"`、`R` = `"\N{RIGHT HALF BLACK CIRCLE}"`）。色の比較はシーケンスを含めた完全一致ではなく、`s/\e\[[\d;]*m//gr` で除いた見た目と、別途「色が復活していること」を確かめる。

| text | args | 期待（シーケンス除去後） |
|---|---|---|
| `あいうえお` | `4, 0, 'X'` | `あいXうえお` |
| `あいうえお` | `4, 2, 'X'` | `あいXえお` |
| `あいうえお` | `5, 3, 'XYZ'` | `あい◖XYZお` |
| `あいうえお` | `5, 2` | `◗◖` |
| `あいうえお` | `5, 1, ''` | `あい◖えお` |
| `あいうえお` | `-3` | `◗お` |
| `あいうえお` | `0, -1` | `あいうえ◖` |
| `あいうえお` | `20, 0, 'X'` | undef |
| `あいうえお` | `20, 0, 'X'`, `pad => 1` | `あいうえお` + 空白 10 個 + `X` |
| `あいうえお` | `5, 2`, `lefthalf => '<', righthalf => '>'` | `><` |
| `''` | `0, 0, 'X'` | `X` |
| `''` | `0` | `''` |

色のテスト: `ansi_substr_line("\e[45mあいうえお\e[m", 5, 3, "XYZ")` の結果が `/^\e\[45mあい◖.*XYZ.*\e\[45mお/` に一致する（半分の文字に元の色、置き換えの後ろで色が復活）。

- [ ] **Step 2: 失敗を確認** — `prove -l t/02_line.t` が FAIL。

- [ ] **Step 3: 実装** — `range` で正規化し、`Text::ANSI::Fold->new(splitwide => 1, lefthalf => ..., righthalf => ...)` の `chops(width => [ $start, $len, -1 ])` で三分割する。返らなかった部分は `''` とみなす。幅は `Text::ANSI::Fold::ansi_width` で測る。

- [ ] **Step 4: 通ることを確認** — `prove -l t` が PASS。

- [ ] **Step 5: コミット** — `Add ansi_substr_line`

### Task 3: コマンドとマニュアル

**Files:**
- Modify: `lib/App/ansisubstr.pm`（Getopt::EX::Hashed のオプションと `run`）
- Create: `script/ansisubstr`（`App::ansisubstr->new->run(@ARGV)` と POD）
- Create: `t/Runner.pm`, `t/Util.pm`（App-ansised から写して `ansised` を `ansisubstr` に置換）
- Test: `t/03_run.t`

**Interfaces:**
- Consumes: `ansi_substr_line`
- Produces: `App::ansisubstr->new->run(@args)` — 終了ステータスを返す。

オプション（`has`）: `pad => ' p '`、`splitwide => ' =s '`、`help => ' h '`、`version => ' v '`。`--splitwide=XY` は `/\A(\X)(\X)?/` で左右を取り、1文字なら左右共通。`'<>'` ハンドラは使わない。

引数の解析は次の設定にする（試作で確認済み: `-4` は位置引数、`4 0 X -p` は pad と `[4 0 X]`、`4 0 -- -x` は `[4 0 -x]`）。オプションは引数の前後どちらに置いてもよい。

```perl
Configure qw(bundling permute),
    'prefix_pattern=--|-(?!\d)', 'long_prefix_pattern=--';
```

位置引数は OFFSET（`/\A-?\d+\z/` 必須）、LENGTH（同じ形、省略可）、REPLACEMENT（省略可）。数が多すぎる、整数でない場合は使い方を表示して終了ステータス 2。

入出力は App-ansised の `run` にならう: STDIN を `:raw` で読み、改行を外して `decode('UTF-8', ..., FB_CROAK)`、失敗したら `ansisubstr: invalid UTF-8 at line N, passed through` を警告してそのまま出力。結果が undef なら、REPLACEMENT がなければ空、あれば元の行を出す。改行を戻して出力。

- [ ] **Step 1: 失敗するテストを書く** — `t/03_run.t` に `test option => ..., stdin => ..., expect => ...` の形で:

| option | stdin | expect |
|---|---|---|
| `4 0 X` | `"あいうえお\n"` | `"あいXうえお\n"` |
| `-4` | `"abcdefgh\n"` | `"efgh\n"` |
| `-4 2 -- -x` | `"abcdefgh\n"` | `"abcd-xgh\n"` |
| `0 0 -- -x` | `"ab\n"` | `"-xab\n"` |
| `1 0 X -p` | `"ab\n"` | `"aXb\n"` |
| `--splitwide='<>' 5 2` | `"あいうえお\n"` | `"><\n"` |
| `20 0 X` | `"ab\ncd"` | `"ab\ncd"` |
| `-p 4 0 X` | `"ab\n"` | `"ab  X\n"` |
| `9` | `"abc\n"` | `"\n"` |
| `1 1 X` | `"ab\ncd"` | `"aX\ncX"` |

終了ステータス: 引数なし、`a`、`1 2 3 4`、`--undefined 1`、`0 0 -x` がそれぞれ 2。不正な UTF-8（`"\xff\n"` をバイトのまま渡す）で出力がそのまま、ステータス 0。

- [ ] **Step 2: 失敗を確認** — `prove -l t/03_run.t` が FAIL。

- [ ] **Step 3: 実装** — `run` とオプション、`script/ansisubstr` を書く。POD は NAME、SYNOPSIS、VERSION、DESCRIPTION（目的、既存の ansicut・ansicolrm との関係、Perl の substr と同じ規則）、OPTIONS、EXAMPLES（spec の例と全角の半分の例）、SEE ALSO（ansifold、ansicut、ansicolrm、Text::ANSI::Fold）、AUTHOR、LICENSE。

- [ ] **Step 4: 通ることを確認** — `prove -l t` が PASS。`minil build` で README.md と META.json を生成し、`cpanm .` で `~/perl5` に入れ、`echo 'あいうえお' | ansisubstr 5 3 XYZ` が `あい◖XYZお` を出すことを確かめる。

- [ ] **Step 5: コミット** — `Add ansisubstr command`
