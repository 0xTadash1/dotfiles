# GPG の鍵

[English](gpg-keys.md)

1つの GPG の鍵で、commit の署名と SSH の認証を行う。副鍵は PC ごとに異なるため、1台で使用を終了しても、ほかの PC には影響しない。

| 鍵                        | 作成する単位               | 用途                                       | 秘密鍵の保管場所         |
| ------------------------- | -------------------------- | ------------------------------------------ | ------------------------ |
| 主鍵                      | 人                         | 副鍵とメールアドレスの追加と失効           | パスワードマネージャのみ |
| 副鍵                      | PC                         | commit と tag の署名、GitHub への SSH 接続 | 各 PC                    |
| 2つ目の identity 用の副鍵 | 2つ目の identity を使う PC | その identity での commit と tag の署名    | 各 PC                    |

2つ目の identity とは、Git で使用する、もう1組の氏名とメールアドレスを指す。`~/Projects/Job/` 以下と、対応する GitHub organization から clone した repository に適用される。

## 原則

- **主鍵の秘密鍵は、パスワードマネージャだけに保管する。** 主鍵とその passphrase を入手した者は、所有者の名義で鍵を追加できる。PC への復元は、以下の手順を実行する間に限る。
- **SSH の接続を無効にするには、GitHub から SSH の鍵を削除する。** SSH の認証では、副鍵の期限切れも失効も検査されない。
- **主鍵のバックアップは、鍵の交換後も破棄しない。** その鍵の危殆化を後から宣言するには、バックアップが必要である。

パスワードマネージャには、次の項目を保管する。

| 項目                 | 用途                                                                               |
| -------------------- | ---------------------------------------------------------------------------------- |
| `primary-secret.asc` | 主鍵の秘密鍵                                                                       |
| passphrase           | 主鍵の秘密鍵のロック解除                                                           |
| `public.asc`         | すべての PC の副鍵を含む公開鍵                                                     |
| `revoke.asc`         | 主鍵の秘密鍵を紛失した場合の、鍵全体の失効 (使用方法はファイル内に記載)            |
| 副鍵の一覧           | fingerprint と PC の対応の記録。鍵自体には、どの PC の副鍵かを示す情報が含まれない |

## アルゴリズムと有効期限

以下の手順の command は、次の2つの変数を使用する。

```sh
algorithm=nistp384/ecdsa
expires=2028-06-30
```

> [!NOTE]
> NIST は、[P-384 を2029年から非推奨とする](https://csrc.nist.gov/News/2026/accelerating-cryptographic-algorithm-transition)。新しいアルゴリズムへの移行に半年を確保できるように、この有効期限とした。

## 主鍵の復元

鍵の変更には主鍵が必要である。変更の前に主鍵を復元し、変更の後に PC から削除する。

> [!IMPORTANT]
> PC から主鍵を削除するまで、同じ shell で実行する。

1. 「[アルゴリズムと有効期限](#アルゴリズムと有効期限)」の2つの変数を設定する。

2. 作業用のディレクトリを作成する。2行目の command が、そのパスを表示する。

   ```sh
   work="$(mktemp -d)"
   echo "$work"
   ```

3. 表示されたディレクトリに、パスワードマネージャの `primary-secret.asc` と `public.asc` を保存する。

4. 2つのファイルをインポートし、自分の鍵として信頼する設定を行う。

   ```sh
   gpg --import "$work/primary-secret.asc" "$work/public.asc"
   primary="$(gpg --show-keys --with-colons "$work/primary-secret.asc" | awk -F: '/^fpr/ { print $10; exit }')"
   echo "$primary:6:" | gpg --import-ownertrust
   ```

## PC からの主鍵の削除

> [!CAUTION]
> 手順 4 で `"$primary"` に続く `!` を省略すると、副鍵も削除される。

1. 公開鍵をエクスポートする。

   ```sh
   gpg --armor --output "$work/public-new.asc" --export "$primary"
   ```

2. パスワードマネージャの `public.asc` を、エクスポートしたファイルに置き換える。

3. [GitHub の設定](https://github.com/settings/keys)で、登録済みの GPG の鍵を削除し、エクスポートしたファイルの内容を新しい鍵として登録する。

   > GitHub は、鍵に含まれる氏名とメールアドレスを、失効したものも含めて一般に公開する。

4. 主鍵の秘密鍵と、作業用のディレクトリを削除する。

   ```sh
   gpg --delete-secret-keys "$primary"'!'
   rm -r "$work"
   ```

5. 一覧の最初の行が `sec#` で始まることを確認する (`#` は、秘密鍵がこの PC に存在しないことを示す)。

   ```sh
   gpg --list-secret-keys
   ```

## PC での使用開始

### PC の準備

1. [PC を設定する](README.ja.md#pc-の設定)。

2. gpg-agent に新しい設定を読み込ませるため、いったん終了させる。

   ```sh
   gpgconf --kill gpg-agent
   ```

3. 新しい shell を開く。

### 副鍵の作成

1. [主鍵を復元する](#主鍵の復元)。

2. この PC の副鍵を作成する。

   ```sh
   gpg --quick-add-key "$primary" "$algorithm" sign,auth "$expires"
   ```

3. この PC で2つ目の identity を使う場合は、そのための副鍵も作成する。

   ```sh
   gpg --quick-add-key "$primary" "$algorithm" sign "$expires"
   ```

   > その identity のアドレスが鍵にない場合は、`gpg --quick-add-uid "$primary" 'NAME <ADDRESS>'` も実行する。

4. 副鍵を一覧表示する。

   ```sh
   gpg --list-secret-keys --with-subkey-fingerprint --with-keygrip
   ```

   > `ssb` の行はこの PC の副鍵、`ssb#` の行はほかの PC の副鍵である。`[SA]` は署名と SSH の両方に使用する副鍵、`[S]` は2つ目の identity 用の副鍵を示す。

5. この PC の副鍵の fingerprint を、パスワードマネージャの「副鍵の一覧」に追記する。

6. gpg-agent が `[SA]` の副鍵を SSH に使用できるようにする。`KEYGRIP` には、その副鍵の keygrip (fingerprint ではない) を指定する。

   ```sh
   gpg-connect-agent 'KEYATTR KEYGRIP Use-for-ssh: true' /bye
   ```

7. その副鍵の、SSH 用の公開鍵を表示する。

   ```sh
   ssh-add -L
   ```

8. 表示された公開鍵を、PC の名前を付けて、[GitHub の設定](https://github.com/settings/keys)に SSH の鍵として登録する。

9. [PC から主鍵を削除する](#pc-からの主鍵の削除)。

### Git での署名の有効化

1. 設定例をコピーする。

   ```sh
   cp ~/.config/git/signing.gitconfig.example ~/.config/git/signing.gitconfig
   ```

2. コピーしたファイルの `0` の並びを、`[SA]` の副鍵の fingerprint に置き換える。末尾の `!` は残す。

3. この PC で2つ目の identity を使う場合は、`[S]` の副鍵を設定する。

   ```sh
   git config --file ~/Projects/Job/signing.gitconfig user.signingKey FINGERPRINT'!'
   ```

### 動作の確認

1. 任意の repository で commit を作成する。

   > macOS では、`pinentry-mac` の入力画面で、passphrase を Keychain に保存する設定を選択する。以後の入力が不要になる。

2. 次の command が、`G` と `[SA]` の副鍵の fingerprint を出力することを確認する。

   ```sh
   git log -1 --format='%G? %GF'
   ```

3. 次の command が、`Hi` と GitHub のユーザー名を出力することを確認する。

   ```sh
   ssh -o ControlPath=none -T git@github.com
   ```

   > `ControlPath=none` は、別の鍵で確立した接続の再利用を防ぐために指定する。

## PC での使用終了

> [!TIP]
> PC の副鍵を新しいものに交換する場合は、その PC での使用を終了してから、改めて使用を開始する。この場合は、すべての手順をその PC で実行してよいが、手順 10 の後に `chezmoi apply` を実行する。

> [!CAUTION]
> 手順 6 で、`*` の付いた副鍵がない状態で `revkey` を実行すると、鍵全体が失効する。確認の文に `entire key` と表示された場合は、`n` と答える。

1. [GitHub の設定](https://github.com/settings/keys)で、使用を終了する PC の SSH の鍵を削除する。

2. パスワードマネージャの「副鍵の一覧」で、その PC の副鍵の fingerprint を確認する。

3. 継続して使用する PC で、[主鍵を復元する](#主鍵の復元)。

4. 鍵の編集を開始する。

   ```sh
   gpg --edit-key "$primary"
   ```

5. 失効させる副鍵ごとに `key FINGERPRINT` と入力し、それらの副鍵だけに `*` が付いたことを確認する。

6. `revkey` と入力し、理由を選択する。

   > 理由には「使用終了」(no longer used) を選択する。第三者が副鍵を入手するおそれがある場合は、「危殆化」(compromised) を選択する。理由は後から変更できない。

7. `save` と入力する。

8. 2つ目の identity をどの PC でも使わなくなる場合は、その氏名とメールアドレスを失効させる。指定する表記は、`gpg --list-keys` の出力に合わせる。

   ```sh
   gpg --quick-revoke-uid "$primary" 'NAME <ADDRESS>'
   ```

9. [PC から主鍵を削除する](#pc-からの主鍵の削除)。

10. 使用を終了する PC が手元にある場合は、その PC から鍵を削除する。

   ```sh
   gpgconf --kill gpg-agent
   rm -r "$GNUPGHOME"
   ```

11. その PC が macOS の場合は、キーチェーンアクセスの `GnuPG` の項目も削除する。

## 有効期限の延長

> [!IMPORTANT]
> P-384 の鍵の有効期限は、2029年以降に延長しない。代わりに、新しいアルゴリズムの主鍵を作成する (手順はこの文書にまだない)。

1. この文書の `expires` を、新しい有効期限に書き換える。以後に作成する副鍵にも、同じ期限が適用される。

2. [主鍵を復元する](#主鍵の復元)。

3. 主鍵と副鍵に、新しい有効期限を設定する。

   ```sh
   gpg --quick-set-expire "$primary" "$expires"
   gpg --quick-set-expire "$primary" "$expires" '*'
   ```

   > `'*'` の対象には、期限切れの副鍵が含まれない。期限切れの副鍵には、`'*'` の代わりに fingerprint を指定する。

4. [PC から主鍵を削除する](#pc-からの主鍵の削除)。

5. ほかのすべての PC で、新しい `public.asc` を `gpg --import` でインポートする (インポートしない PC では、元の有効期限を過ぎると署名できなくなる)。

## トラブルシューティング

| 症状                                                                                    | 原因                                                                            | 対処                                                                                                      |
| --------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------- |
| commit が `Unusable secret key` で失敗する                                              | 副鍵の有効期限が切れている                                                      | [有効期限を延長する](#有効期限の延長)。ほかの PC で延長済みの場合は、新しい `public.asc` をインポートする |
| アプリケーションからの commit が `No secret key` で失敗する                             | shell を経由せずに起動したアプリケーションには、`GNUPGHOME` が設定されない      | shell から commit する                                                                                    |
| `agent refused operation` と表示される。または、SSH の入力画面が別の shell に表示される | GUI の pinentry を使用しない環境では、最後に開いた shell に入力画面が表示される | 現在の shell で `gpg-connect-agent UPDATESTARTUPTTY /bye` を実行し、再試行する                            |
