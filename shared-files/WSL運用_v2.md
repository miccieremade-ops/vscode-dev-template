# WSL運用 v2：プロジェクト分離とWindows文書共有

## 1. 目的

- `project-A` のLLMには、原則として `project-A` の開発ファイルと共有文書だけを見せる。
- `project-B` など、他プロジェクトの情報を誤ってコンテキストへ含めない。
- LLMの誤操作による、他プロジェクトやWindows全体への影響を抑える。
- Markdown文書はWindows側のObsidian Vaultで一元管理する。
- VS CodeのWSLリモート接続は従来どおり利用できるようにする。

## 2. 全体構成

### 2.1 ディレクトリ構成

```text
Windows
├─ D:\docs\                         Obsidian Vault
└─ D:\projects\                     LLM共有文書

WSL（共通ホスト）
└─ /home/user/projects/             Project root directory
    ├─ project-A/
    └─ project-B/

project-A用PJコンテナ
├─ /workspace/                       project-Aのソース
└─ /workspace/docs/                  D:\projects\project-A
```

重要事項：WSLホストからは `/mnt/c` や `/mnt/d` を参照できる。したがって、**LLMや自動化ツールはWSLホストで直接実行せず、必ず対象PJコンテナ内で実行する**。


### 2.2 WSL マウント設定：`automount.enabled=true`

固定ドライブを既定で `/mnt` 配下へマウントする。
VS CodeのWSLリモート接続では `automount.enabled=true` が必須となる。
そのため、WSLホストは分離境界として扱えない。代わりに、PJコンテナへ必要なディレクトリだけを明示的にマウントする。

参考：[Microsoft Learn - Advanced settings configuration in WSL](https://learn.microsoft.com/en-us/windows/wsl/wsl-config)

## 3. フォルダ構成

### Windows：docs

- Obsidianで利用する。
- `planning`は人間専用の企画資料とし、PJコンテナへマウントしない。
- `dev`はLLM共有文書へのJunctionとする。

```text
D:\docs\
└─ projects\
    ├─ project-A\
    │  ├─ planning\ ・・・ 企画
    │  └─ dev\      ・・・ LLM共有（D:\projects\project-A）
    │      ├─ context\　　　　・・・・　会話ログ
    │      ├─ design\　　　　　・・・・　設計書
    │      └─ operations\　　・・・・　計画、タスク管理
    │         └─ review\　　　・・・・　レビュー結果
    │
    ├─ project-B\
    │  ├─ planning\
    │  └─ dev\
    │
    └─ project-C\
       ├─ planning\
       └─ dev\
```

### Windows：LLM共有

- WSLを経由して、対象PJコンテナへ公開する文書を配置する。

```text
D:\projects\
├─ project-A\
│  ├─ context\
│  ├─ design\
│  └─ operations\
│     └─ review\
│
├─ project-B\
└─ project-C\
```

### WSL：Project

```text
/home/user/projects/project-A/
├─ src/
├─ tests/
├─ docker/
├─ .devcontainer/
└─ docs/    ・・・ /mnt/d/projects/project-A
   ├─ context/
   ├─ design/
   └─ operations/
      └─ review/

project-A用PJコンテナ
└─ /workspace/
   ├─ src/
   ├─ tests/
   ├─ docker/
   └─ docs/    ・・・ D:\projects\project-A\
      ├─ context/
      ├─ design/
      └─ operations/
         └─ review/
```

## 4. リンク／マウント構成

### Windows：docsへのリンク

#### リンク元（LLM共有）
```text
D:\projects\project-A
```
#### リンク先（docs）
```text
D:\docs\projects\project-A\dev
```
#### リンク設定（Junction）
```cmd
mklink /J D:\docs\projects\project-A\dev D:\projects\project-A
```

### WSL：マウント

#### マウント元（Windows）
```text
Windowsの固定ドライブ（C:、D:など）
```
#### マウント先（WSL）
```text
C: → /mnt/c
D: → /mnt/d
```
#### マウント設定
```ini
[automount]
enabled=true
mountFsTab=true

[interop]
enabled=true
appendWindowsPath=true
```

- `enabled=true`：VS Code WSLリモート接続との互換性を優先する。
- `mountFsTab=true`：既定値だが、設定意図を明確にするため記載する。
- `interop`：Windowsプロセス起動とWindows PATH連携を維持する。
- `/etc/fstab`にPJ別のDrvFsマウントは登録しない。

設定変更後はPowerShellからWSLを再起動する。

```powershell
wsl --shutdown
```

### WSL：リンク

#### リンク元（マウントドライブ）
```text
/mnt/d/projects/project-A
```
#### リンク先（project）
```text
/home/user/projects/project-A/docs
```
#### リンク設定
WSLホストには、対象PJのWindows共有文書を参照する `docs` シンボリックリンクを作成する。
```bash
ln -s /mnt/d/projects/project-A /home/user/projects/project-A/docs
```

このリンクにより、WSLホストからも対象PJの共有文書を参照できる。
PJコンテナでは、このシンボリックリンクに依存せず、対象PJのWindows共有文書を `/workspace/docs` へ個別にマウントする。これにより、WSL側の利便性を維持しつつ、コンテナには対象PJだけを公開する。

project-A用PJコンテナには、次の2つだけを渡す。

1. `/home/user/projects/project-A`：ソースコード
2. `/mnt/d/projects/project-A`：LLM共有文書


Dockerソケットを渡すと、コンテナから別コンテナやホスト側マウントを操作でき、PJ分離を回避できるため、原則として使用しない。


## 5. 運用分類

この構成の主目的は、他PJの誤参照、コンテキスト汚染、通常権限での誤操作を抑えることである
誤動作抑制の対策として、運用分離と強制分離がある。

- **運用分離**：ディレクトリ構成＋WSL＋VS Codeワークスペース
- **強制分離**：コンテナ化により、対象PJだけをマウント

### 運用分離

運用分離とは、他PJをOSレベルで見えなくするのではなく、通常の作業場所、VS Codeの表示範囲、検索対象、LLMへ渡すコンテキストを対象PJへ揃えることである。

例えばproject-Aの作業では、VS Codeで `/home/user/projects/project-A` だけを開き、その配下だけをLLMの通常の探索対象にする。他PJはワークスペースに置かない。ただし、LLMがシェルを使って `/mnt/d/projects/project-B` を直接指定すれば参照できる。

運用分離の目的と効果は次のとおりである。

| 目的 | 運用分離の効果 | 理由 |
|---|---:|---|
| コンテキスト汚染を減らす | ○ | 通常の検索とファイル選択が対象PJから始まるため、他PJが混入しにくい |
| 日常的な誤操作を減らす | ○ | VS Codeのツリーや通常の相対パスに他PJが現れない |
| 類似名の別PJファイルを誤編集しにくくする | ○ | PJごとにウィンドウとルートを分けるため、候補を取り違えにくい |
| 他PJの参照を完全に禁止する | × | `/mnt/d` から他PJを直接指定できる |
| LLMの暴走による広範囲探索を防ぐ | △ | 通常の探索範囲は狭くなるが、任意のシェル操作までは阻止できない |
| 悪意ある命令やコードから保護する | × | 運用ルールと指示ファイルはOSのアクセス制御ではない |

### 運用分離の効果

効果は**コンテキスト汚染と日常的な事故の低減**に限定する。
セキュリティ上の強制隔離として評価してはならない。

### 強制分離

LLMからの参照を完全に制限するには、コンテナ化を行う。（強制分離）
PJごとのコンテナに必要な文書だけをマウントすることで、他PJをコンテナ内から参照できなくすることができる。

例えばproject-Aのコンテナには、次だけを公開する。

```
/home/user/projects/project-A
/mnt/d/projects/project-A
```

`/mnt/d`や`/home/user/projects`全体はマウントしない。
これにより、他PJの誤参照やコンテキスト汚染を技術的に抑制できる。ただし、コンテナを完全なセキュリティ境界とはみなさない。

## 6. 方式比較

| 要件                        | PJ別fstabマウント | 一括マウント＋リンク | 推奨：PJコンテナ |
| ------------------------- | -----------: | ---------: | --------: |
| VS Code WSLとの共存           |            ○ |          ○ |         ○ |
| fstabの管理負荷                |            △ |          ○ |         ○ |
| 他PJの誤参照防止                 |           ○※ |          × |         ○ |
| `automount=true` 時の実効的な分離 |            × |          × |         ○ |
| 起動中PJだけを公開                |            × |          × |         ○ |
| 導入の簡単さ                    |            ○ |          ◎ |         △ |

※ `automount=false` など、同じWindowsドライブへ到達する別経路を閉じた場合に限る。


# フォルダ構成初期化スクリプト

### 設定の順番

１．Windows d:\project のフォルダ作成 
２．Windows d:\docs\project へのリンク作成 
３．WSL側の初期フォルダ作成＆リンク作成


### スクリプト

create-project_v5.bat

実行方法
- 第1引数：Project-Name
- 第2引数：WSL_DISTRO（任意：未指定時はデフォルトWSL）
- 実行場所は問わない

```
.\create-project_v5.bat PROJECT_NAME WSL_DISTRO
```

# 参考：Link

* ファイルシステム上で、別の場所にある実体を参照する仕組みの総称。
```text id="x1"
Link
├─ Junction
├─ Symbolic Link
└─ Hard Link
```

## Junction

フォルダ専用のWindows独自リンク
* 古くから存在するWindowsが持つリンク機能の一種。
* 対象はフォルダのみ。
* ExplorerやObsidianから普通のフォルダに見える
* Windowsアプリとの相性が非常に良い
* 正式には「Directory Junction（ディレクトリジャンクション）」。


## Symbolic Link

UNIX/Linux の symlink に近い汎用リンク
* ファイルもフォルダも可
* Linuxとの互換性が高い
* ネットワークパスも可
* 一部古いWindowsアプリで問題になることがある

## Hard Link

同じ実体に複数の名前を付ける仕組み
* ファイルのみ
* 「リンク先」という概念がない
* どちらが本物か存在しない
* Linuxの inode に近い

### リンクタイプ比較

| 項目              | Junction | Symbolic Link         | Hard Link        |
| --------------- | -------- | --------------------- | ---------------- |
| `mklink` オプション  | `/J`     | `/D`（フォルダ） `/H`（ファイル） | `/H`             |
| 対象              | フォルダのみ   | ファイル・フォルダ             | ファイルのみ           |
| 実体が別ドライブでも可     | ○        | ○                     | ×                |
| ネットワークパス可       | ×        | ○                     | ×                |
| Linuxのsymlink互換 | ×        | ○                     | ×                |
| 削除すると実体が消えるか    | ×        | ×                     | △（最後のリンクを消すと消える） |
| Obsidian利用      | ○        | ○                     | 実質×              |

### mklink コマンド

```text
mklink /J → Junction
mklink /D → Symbolic Link
mklink /H → Hard Link
```


## Obsidianでの利用

| 種類            | Obsidian |
| ------------- | -------- |
| Junction      | ○        |
| Symbolic Link | ○        |
| Hard Link     | ×        |




