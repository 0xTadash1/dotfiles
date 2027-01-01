# GPG keys

[日本語](gpg-keys.ja.md)

One GPG key signs commits and authenticates SSH. Each machine has its own subkeys, so the other machines are not affected when you stop using the key on one of them.

| Key                          | One for each         | Used for                                        | Secret key is in      |
| ---------------------------- | -------------------- | ----------------------------------------------- | --------------------- |
| Primary key                  | person               | Adding and revoking subkeys and email addresses | Password manager only |
| Subkey                       | machine              | Commits, tags and SSH connections to GitHub     | That machine          |
| Subkey for a second identity | machine that uses it | Commits and tags with that identity             | That machine          |

A second identity is another name and email address for Git. It applies in `~/Projects/Job/`, and in clones from the GitHub organization that goes with it.

## Rules

- **Keep the primary secret key only in the password manager.** Anyone who has it and its passphrase can add keys in your name. Restore it on a machine only for the procedures below.
- **To stop SSH access, delete the SSH key on GitHub.** SSH does not check whether a subkey has expired or was revoked.
- **Never discard the backup of a primary key**, even after you replace the key. Only with it can you declare later that the key was compromised.

The password manager holds:

| Entry                | Purpose                                                                          |
| -------------------- | -------------------------------------------------------------------------------- |
| `primary-secret.asc` | The primary secret key                                                           |
| Passphrase           | Unlocks the primary secret key                                                   |
| `public.asc`         | The public key with the subkeys of all machines                                  |
| `revoke.asc`         | Revokes the whole key if the primary secret key is lost (the file explains how)  |
| List of subkeys      | Tells which machine each fingerprint belongs to, because the key itself does not |

## Algorithm and expiration date

The commands below use these two variables:

```sh
algorithm=nistp384/ecdsa
expires=2028-06-30
```

> [!NOTE]
> NIST [deprecates P-384 from 2029](https://csrc.nist.gov/News/2026/accelerating-cryptographic-algorithm-transition). The date leaves half a year to move to a new algorithm.

## Restore the primary key

To change the key, you need the primary key. Restore it first, and remove it from the machine after the change.

> [!IMPORTANT]
> Use the same shell until the primary key is removed.

1. Set the two variables in [Algorithm and expiration date](#algorithm-and-expiration-date).

2. Create a directory. The second line prints its path:

   ```sh
   work="$(mktemp -d)"
   echo "$work"
   ```

3. Save `primary-secret.asc` and `public.asc` from the password manager in that directory.

4. Import both files, and trust the key as your own:

   ```sh
   gpg --import "$work/primary-secret.asc" "$work/public.asc"
   primary="$(gpg --show-keys --with-colons "$work/primary-secret.asc" | awk -F: '/^fpr/ { print $10; exit }')"
   echo "$primary:6:" | gpg --import-ownertrust
   ```

## Remove the primary key from the machine

> [!CAUTION]
> Keep the `!` after `"$primary"` in step 4. Without it, gpg deletes the subkeys too.

1. Export the public key:

   ```sh
   gpg --armor --output "$work/public-new.asc" --export "$primary"
   ```

2. Replace `public.asc` in the password manager with the exported file.

3. In the [GitHub settings](https://github.com/settings/keys), delete the GPG key, and add the content of the exported file as a new one.

   > GitHub shows the names and email addresses of the key to everyone, including revoked ones.

4. Delete the primary secret key and the directory:

   ```sh
   gpg --delete-secret-keys "$primary"'!'
   rm -r "$work"
   ```

5. Check that the first line of the list starts with `sec#` (the `#` means that the secret key is not on this machine):

   ```sh
   gpg --list-secret-keys
   ```

## Start using the key on a machine

### Prepare the machine

1. [Set up the machine](README.md#set-up-a-machine).

2. Stop gpg-agent, so that it reads its new configuration:

   ```sh
   gpgconf --kill gpg-agent
   ```

3. Open a new shell.

### Create the subkeys

1. [Restore the primary key](#restore-the-primary-key).

2. Create the subkey of this machine:

   ```sh
   gpg --quick-add-key "$primary" "$algorithm" sign,auth "$expires"
   ```

3. If this machine uses a second identity, create a subkey for it too:

   ```sh
   gpg --quick-add-key "$primary" "$algorithm" sign "$expires"
   ```

   > If the key does not have the address of that identity yet, also run `gpg --quick-add-uid "$primary" 'NAME <ADDRESS>'`.

4. List the subkeys:

   ```sh
   gpg --list-secret-keys --with-subkey-fingerprint --with-keygrip
   ```

   > `ssb` marks a subkey of this machine, and `ssb#` one of another machine. `[SA]` signs and is used for SSH, and `[S]` is the one for a second identity.

5. Add the fingerprints of the subkeys of this machine to the list of subkeys in the password manager.

6. Let gpg-agent use the `[SA]` subkey for SSH. Replace `KEYGRIP` with its keygrip (not its fingerprint):

   ```sh
   gpg-connect-agent 'KEYATTR KEYGRIP Use-for-ssh: true' /bye
   ```

7. Print its public key for SSH:

   ```sh
   ssh-add -L
   ```

8. Add it as an SSH key in the [GitHub settings](https://github.com/settings/keys), under the name of the machine.

9. [Remove the primary key from the machine](#remove-the-primary-key-from-the-machine).

### Turn on signing in Git

1. Copy the example:

   ```sh
   cp ~/.config/git/signing.gitconfig.example ~/.config/git/signing.gitconfig
   ```

2. In the copy, replace the zeros with the fingerprint of the `[SA]` subkey. Keep the `!` after it.

3. If this machine uses a second identity, set the `[S]` subkey for it:

   ```sh
   git config --file ~/Projects/Job/signing.gitconfig user.signingKey FINGERPRINT'!'
   ```

### Check the result

1. Make a commit in any repository.

   > On macOS, choose to save the passphrase in the Keychain when `pinentry-mac` asks for it. You then do not have to enter it again.

2. Check that this command prints `G` and the fingerprint of the `[SA]` subkey:

   ```sh
   git log -1 --format='%G? %GF'
   ```

3. Check that this command prints `Hi` and your GitHub user name:

   ```sh
   ssh -o ControlPath=none -T git@github.com
   ```

   > `ControlPath=none` prevents `ssh` from reusing a connection that another key opened.

## Stop using the key on a machine

> [!TIP]
> To replace the subkeys of a machine, stop using the key on it and start again. In that case, you can do all steps on that machine, but run `chezmoi apply` after step 10.

> [!CAUTION]
> In step 6, `revkey` revokes the whole key if no subkey has a `*`. If gpg asks about the `entire key`, answer `n`.

1. Delete the SSH key of the machine in the [GitHub settings](https://github.com/settings/keys).

2. Look up the fingerprints of its subkeys in the list of subkeys in the password manager.

3. On a machine that you keep, [restore the primary key](#restore-the-primary-key).

4. Open the key for editing:

   ```sh
   gpg --edit-key "$primary"
   ```

5. Enter `key FINGERPRINT` for each subkey to revoke. Check that these, and no others, have a `*`.

6. Enter `revkey`, and choose a reason.

   > The reason is "no longer used", or "compromised" if someone else may get the subkeys. You cannot change it later.

7. Enter `save`.

8. If no machine uses the second identity anymore, revoke its name and address. Write them as `gpg --list-keys` shows them:

   ```sh
   gpg --quick-revoke-uid "$primary" 'NAME <ADDRESS>'
   ```

9. [Remove the primary key from the machine](#remove-the-primary-key-from-the-machine).

10. If you still have the other machine, delete the keys on it:

   ```sh
   gpgconf --kill gpg-agent
   rm -r "$GNUPGHOME"
   ```

11. On macOS, also delete the `GnuPG` items there in Keychain Access.

## Extend the expiration date

> [!IMPORTANT]
> Do not extend a P-384 key beyond 2028. Create a new primary key with a newer algorithm instead, which this document does not cover yet.

1. Change `expires` in this document to the new date. New subkeys then get the same date.

2. [Restore the primary key](#restore-the-primary-key).

3. Set the date for the primary key and for the subkeys:

   ```sh
   gpg --quick-set-expire "$primary" "$expires"
   gpg --quick-set-expire "$primary" "$expires" '*'
   ```

   > `'*'` skips subkeys that have already expired. Give their fingerprints instead.

4. [Remove the primary key from the machine](#remove-the-primary-key-from-the-machine).

5. On every other machine, import the new `public.asc` with `gpg --import` (otherwise, gpg there stops signing at the old date).

## Troubleshooting

| Symptom                                                              | Cause                                                          | Remedy                                                                                                                           |
| -------------------------------------------------------------------- | -------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- |
| A commit fails with `Unusable secret key`                            | The subkey has expired                                         | [Extend the expiration date](#extend-the-expiration-date), or import the new `public.asc` if another machine has already done so |
| A commit from an app fails with `No secret key`                      | An app that no shell started does not know `GNUPGHOME`         | Commit from a shell                                                                                                              |
| `agent refused operation`, or the prompt for SSH is in another shell | Without a graphical pinentry, the newest shell gets the prompt | Run `gpg-connect-agent UPDATESTARTUPTTY /bye` in the current shell, and try again                                                |
