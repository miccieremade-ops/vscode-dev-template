# WSL 環境構築手順（Ubuntu 26.04 LTS）

## 実施目的

Windows 上で Linux 開発環境を用意するため、WSL（Windows Subsystem for Linux）を有効化し、
最新の Ubuntu（26.04 LTS）のインスタンスを作成する。

- 作業日: 2026-07-04
- 対象マシン: Windows 11 Pro (10.0.26200.8655)
- 作業シェル: PowerShell

---

## 前提・確認事項

作業前に WSL の現状を確認したところ、**WSL 本体はすでにインストール済み**だった。
そのため本手順では「WSL の新規インストール」ではなく「Ubuntu ディストリビューションの追加」が主作業となる。

確認コマンド:

```powershell
wsl --status        # WSL の既定バージョン・状態
wsl --version       # WSL / カーネルのバージョン
wsl --list --verbose   # インストール済みディストリビューション一覧
```

確認結果（抜粋）:

| 項目 | 値 |
| --- | --- |
| WSL バージョン | 2.7.8.0 |
| カーネルバージョン | 6.18.33.1-1 |
| 既定バージョン | WSL2 |
| インストール済みディストリ | なし |

---

## 実行手順

### 1. インストール可能なディストリビューションを確認

```powershell
wsl --list --online
```

一覧から、最新の Ubuntu LTS は **Ubuntu-26.04（Ubuntu 26.04 LTS）** であることを確認した。
（他に Ubuntu-24.04 / Ubuntu-22.04 なども選択可能）

### 2. Ubuntu 26.04 をインストール

初回起動時の対話式セットアップ（ユーザー名／パスワード入力）で処理が止まらないよう、
`--no-launch` を付けて「登録のみ」を行う。

```powershell
wsl --install -d Ubuntu-26.04 --no-launch
```

→ 「ディストリビューションが正常にインストールされました」と表示されれば成功。

### 3. インストール結果の確認

```powershell
wsl --list --verbose
```

| NAME | STATE | VERSION |
| --- | --- | --- |
| Ubuntu-26.04 | Stopped | 2 |

WSL2 上の Ubuntu-26.04 が既定ディストリビューション（`*`）として登録された。

### 4. 起動・動作確認

root ユーザーでコマンドを実行し、正常に起動することを確認する。

```powershell
wsl -d Ubuntu-26.04 -u root -- bash -c "cat /etc/os-release | grep PRETTY; uname -r; whoami"
```

確認結果:

```
PRETTY_NAME="Ubuntu 26.04 LTS"
6.18.33.1-microsoft-standard-WSL2
root
```

### 5. 【要ユーザー操作】初回ユーザーの作成

パスワード設定を伴う対話式のため、この手順は本人が手動で実施する。
以下を実行すると、初回のみユーザー名・パスワードの入力を求められる。

```powershell
wsl -d Ubuntu-26.04
```

作成したユーザーは自動的に sudo グループに追加され、既定ログインユーザーになる。

> ※ ユーザーを作らず root のまま使うこともできるが、通常は一般ユーザーの作成を推奨。

---

## 詰まった点と対応

### 1. WSL コマンドの出力が文字化けした

**現象**: `wsl --status` などの実行結果が `�0�0�0...` のように全て文字化けした。

**原因**: WSL の日本語出力は UTF-16LE で、PowerShell 側のコンソール出力エンコーディングと不一致だったため。

**対応**: コンソールの出力エンコーディングを明示的に設定してから実行することで解消した。

```powershell
$OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
wsl --list --verbose
```

### 2. WSL 本体がすでに入っていた

**現象**: `wsl --install` を単純実行すると既定ディストリの再インストール扱いになりかねない。

**対応**: 先に `wsl --status` / `wsl --list --verbose` で現状を確認し、
「本体は導入済み・ディストリは未導入」と切り分けてから、
`-d Ubuntu-26.04` でディストリのみを追加した。

### 3. 初回セットアップの対話プロンプトで処理が停止する懸念

**現象**: `wsl --install -d <Distro>` は初回起動時にユーザー名・パスワードの対話入力を要求し、
自動実行（非対話）環境では応答待ちで止まってしまう。

**対応**: `--no-launch` オプションを付けて「登録のみ」を行い、対話セットアップを分離した。
ユーザー作成は上記「手順 5」として本人が手動で実施する形にした。

---

## よく使うコマンド（メモ）

```powershell
wsl -d Ubuntu-26.04            # 起動
wsl --shutdown                 # 全ディストリ停止
wsl --list --verbose           # 一覧・状態確認
wsl --unregister Ubuntu-26.04  # 登録解除（インスタンス削除。データも消えるので注意）
wsl --set-default Ubuntu-26.04 # 既定ディストリに設定
```
