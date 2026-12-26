# zsh

macOS と Linux の両方で同じシェル関数を動かすための、OS 差のシムと、その配線。

## 構成

| パス | 内容 |
|---|---|
| `functions/` | シェル関数の実体（`.sh`）。OS 非依存の唯一の実装。 |
| `common.nix` | 共通ベース。`functions/*.sh` を読み込む。 |
| `darwin.nix` | **Mac (nix-darwin) 用**エントリポイント。`common.nix` を読み込む。 |
| `nixos.nix` | **NixOS 用**エントリポイント。`common.nix` + Linux 固有差分（ssh-agent）。 |

シェル関数の実装は 1 箇所（`functions/`）に集約し、2 つの OS 向けエントリポイントが
同じ実装を読み込む。これにより Mac と NixOS で関数の二重管理を避ける。

## 関数

| ファイル | 主な関数 |
|---|---|
| `functions/os.sh` | `_is_darwin` `_sed_i` `_open` `_linux_only`（OS 差を吸収するシム） |

関数の中で `uname` や `sed -i` を直接書くと、編集直後に `.claude/hooks/static-check.sh` が知らせる。

### 公開範囲

稼働環境のシェル関数は、git の補助・ops・ドキュメント変換など多数のモジュールを持つ。ここに収めているのは、OS の差をシェル側で吸収する方法を示す `os.sh` だけである。

## 配線

| デバイス | import するエントリポイント |
|---|---|
| `devices/macbook` | `darwin.nix` |
| `devices/common`（Linux） | `nixos.nix` |
