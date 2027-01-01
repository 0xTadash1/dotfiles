# dotfiles

[English](README.md)

macOS と Linux で使用するプログラムの、個人用の設定ファイルである。[chezmoi](https://www.chezmoi.io/) で管理する。

## 依存関係

次のプログラムは、chezmoi で設定ファイルを配置する前にインストールする。

| プログラム                                                   | 用途                                                           |
| ------------------------------------------------------------ | -------------------------------------------------------------- |
| [Homebrew](https://brew.sh/) (macOS)                         | ほかのプログラムのインストール                                 |
| [chezmoi](https://www.chezmoi.io/)                           | 設定ファイルの配置                                             |
| [Git](https://git-scm.com/)                                  | この repository と、プラグインなどの外部の repository の clone |
| [Bitwarden CLI](https://bitwarden.com/help/cli/)             | Git に設定する氏名とメールアドレスの取得                       |
| [GnuPG](https://gnupg.org/) 2.4 以降                         | commit の署名と SSH の認証                                     |
| [pinentry-mac](https://github.com/GPGTools/pinentry) (macOS) | GPG の鍵の passphrase の入力                                   |
| Zsh (macOS には付属)                                         | 設定の対象となる shell                                         |

> [!WARNING]
> `pinentry-mac` がインストールされていなくても、chezmoi は警告を出さない。その場合、`gpg-agent.conf` に `pinentry-mac` が設定されない。後からインストールしたときは、`chezmoi apply` を再実行する。

## PC の設定

1. 依存関係をインストールする。macOS では、Homebrew をインストールした後に、次を実行する。

   ```sh
   brew install chezmoi git bitwarden-cli gnupg pinentry-mac
   ```

   > Linux では、表に「(macOS)」と記載のないプログラムを、ディストリビューションのパッケージマネージャでインストールする。

2. Bitwarden にログインし、ロックを解除する。

   ```sh
   bw login
   export BW_SESSION="$(bw unlock --raw)"
   ```

   > ロックの解除は、この shell でだけ有効である。次の手順も同じ shell で実行する。

3. 設定ファイルを配置する。

   ```sh
   chezmoi init --apply 0xTadash1
   ```

   > macOS では、キーボードや Dock などのシステム設定も変更される。

4. macOS では、Brewfile に記載したプログラム (Neovim、delta など) をインストールする。

   ```sh
   brew bundle --file ~/.config/homebrew/Brewfile
   ```

   > Linux では、Git の設定が使用する Neovim と delta を、少なくともインストールする。

5. Zsh の設定を読み込む次の内容で、`~/.zsh/.zshrc` を作成する。

   ```sh
   eval "$(/opt/homebrew/bin/brew shellenv)"
   . "$ZDOTDIR/init.zsh"
   ```

   > 1行目は、Apple silicon の Mac でだけ必要である。Homebrew でインストールしたプログラムをプラグインが検出できるように、2行目より前に置く。

   > `.zshrc` は変更が多いため、この repository では管理しない。

6. 新しい shell を開く。

7. この PC で [GPG の鍵の使用を開始する](gpg-keys.ja.md#pc-での使用開始)。

## 文書

| 文書                                      | 内容                                         |
| ----------------------------------------- | -------------------------------------------- |
| [GPG の鍵](gpg-keys.ja.md)                | PC での使用開始と終了、有効期限の延長        |
| [検証用コンテナ](../.container/README.md) | Linux コンテナを使用した、Zsh の設定のテスト |
