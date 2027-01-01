# dotfiles

[日本語](README.ja.md)

My configuration files for programs on macOS and Linux, managed with [chezmoi](https://www.chezmoi.io/).

## Dependencies

Install these programs before chezmoi places the files.

| Program                                                      | Purpose                                            |
| ------------------------------------------------------------ | -------------------------------------------------- |
| [Homebrew](https://brew.sh/) (macOS)                         | Installs the other programs                        |
| [chezmoi](https://www.chezmoi.io/)                           | Places the files                                   |
| [Git](https://git-scm.com/)                                  | Clones this repository and others, such as plugins |
| [Bitwarden CLI](https://bitwarden.com/help/cli/)             | Supplies the names and email addresses for Git     |
| [GnuPG](https://gnupg.org/) 2.4 or later                     | Signs commits and authenticates SSH                |
| [pinentry-mac](https://github.com/GPGTools/pinentry) (macOS) | Asks for the passphrase of the GPG key             |
| Zsh (included in macOS)                                      | Runs as the shell that the files configure         |

> [!WARNING]
> chezmoi gives no warning if `pinentry-mac` is missing, and leaves it out of `gpg-agent.conf`. If you install it later, run `chezmoi apply` again.

## Set up a machine

1. Install the dependencies. On macOS, after Homebrew itself:

   ```sh
   brew install chezmoi git bitwarden-cli gnupg pinentry-mac
   ```

   > On Linux, install the ones without "(macOS)" with the package manager of the distribution.

2. Log in to Bitwarden and unlock it:

   ```sh
   bw login
   export BW_SESSION="$(bw unlock --raw)"
   ```

   > Only this shell can read from Bitwarden now, so use it for the next step too.

3. Place the files:

   ```sh
   chezmoi init --apply 0xTadash1
   ```

   > On macOS, this also changes system settings, such as those of the keyboard and the Dock.

4. On macOS, install the programs in the Brewfile (Neovim, delta and others):

   ```sh
   brew bundle --file ~/.config/homebrew/Brewfile
   ```

   > On Linux, install at least Neovim and delta, because the Git configuration uses them.

5. Create `~/.zsh/.zshrc` with these lines, which load the Zsh configuration:

   ```sh
   eval "$(/opt/homebrew/bin/brew shellenv)"
   . "$ZDOTDIR/init.zsh"
   ```

   > The first line is only for Macs with Apple silicon. It must come first, so that the plugins find the programs from Homebrew.

   > This repository leaves out `.zshrc` because it changes often.

6. Open a new shell.

7. [Start using the GPG key on the machine](gpg-keys.md#start-using-the-key-on-a-machine).

## Documents

| Document                                          | Content                                                                          |
| ------------------------------------------------- | -------------------------------------------------------------------------------- |
| [GPG keys](gpg-keys.md)                           | Start and end of use on a machine, extending the expiration date |
| [Verification container](../.container/README.md) | Testing the Zsh configuration in a Linux container                               |
