<div align="center">

<img src="assets/icon.svg" width="96" height="96" alt="dnfz icon">

# dnfz

**Fuzzy-find, install and remove Fedora packages from your terminal.**

dnfz puts [fzf](https://github.com/junegunn/fzf) in front of `dnf`, so you can search more than 70,000 packages as you type, read the details beside the list and install several packages in one go.

![Shell: Bash](https://img.shields.io/badge/shell-bash-4EAA25?logo=gnubash&logoColor=white)
![Platform: Fedora](https://img.shields.io/badge/platform-Fedora-51A2DA?logo=fedora&logoColor=white)
![Package manager: dnf5](https://img.shields.io/badge/package%20manager-dnf5-294172)
![Powered by fzf](https://img.shields.io/badge/powered%20by-fzf-e11d48)

[Features](#features) · [Requirements](#requirements) · [Installation](#installation) · [Usage](#usage) · [Key bindings](#key-bindings) · [How it works](#how-it-works) · [Troubleshooting](#troubleshooting)

</div>

---

## Features

- **Fast search.** dnfz saves the package list to a local file, so results appear as you type and don't wait on the network.
- **Clean list.** The results show only package names. The version, repository, description and the rest of `dnf info` appear in a pane on the right.
- **Installed markers.** Installed packages have a green `●`, which updates after each install or removal.
- **Several packages at once.** Mark packages with `Tab`, then install or remove them all with a single `sudo dnf` command.
- **File lists.** Press `Ctrl-L` to see the files a package contains before you install it.
- **No duplicates.** dnfz shows only the newest version of each package, built for your system's architecture or `noarch`. Duplicate 32-bit (`i686`) entries are left out.
- **One file.** dnfz is a single Bash script with no build step and no runtime besides `dnf` and `fzf`.

## Requirements

| Dependency | Version | Notes |
|---|---|---|
| Fedora (or another dnf-based distribution) | — | Built and tested on Fedora with `dnf5`. |
| `dnf` | dnf5 | Uses `dnf repoquery` and `dnf info`. |
| [`fzf`](https://github.com/junegunn/fzf) | 0.35 or later | Needed for preview labels and focus events. |
| `bash` | 4.0 or later | Fedora's default Bash is fine. |
| `sudo` | — | Only used when you install or remove a package. |

Install fzf from the Fedora repositories:

```bash
sudo dnf install fzf
```

## Installation

### 1. Clone the repository

```bash
git clone https://github.com/wfoyt/dnfz.git
cd dnfz
```

### 2. Put `dnfz` on your `PATH`

Choose **one** of the following.

**Symlink (recommended).** A `git pull` then updates the command straight away.

```bash
mkdir -p ~/.local/bin
ln -sf "$PWD/dnfz" ~/.local/bin/dnfz
```

**Copy for your user only.**

```bash
install -Dm755 dnfz ~/.local/bin/dnfz
```

**Install for every user on the system.**

```bash
sudo install -Dm755 dnfz /usr/local/bin/dnfz
```

### 3. Check that `~/.local/bin` is on your `PATH`

Fedora adds `~/.local/bin` to your `PATH` by default. If your shell can't find `dnfz`, add this line to `~/.bashrc` (or your shell's startup file) and open a new terminal:

```bash
export PATH="$HOME/.local/bin:$PATH"
```

### 4. Check the installation

```bash
dnfz -h
```

The first full run builds the package list, which usually takes about a second.

### Uninstall

```bash
rm ~/.local/bin/dnfz          # or: sudo rm /usr/local/bin/dnfz
rm -rf ~/.cache/dnfz          # remove the saved package list
```

## Usage

```text
dnfz [-r] [-i] [-h] [query]
```

| Command | What it does |
|---|---|
| `dnfz` | Search all available packages. |
| `dnfz neovim` | Open with `neovim` already typed in the search box. |
| `dnfz -i` | Show installed packages only. This is handy for removing packages. |
| `dnfz -r` | Refresh dnf metadata (`dnf makecache`) and rebuild the package list. |
| `dnfz -h` | Show help. |

Options can be combined. For example, `dnfz -i python3` lists installed packages and starts with `python3` in the search box.

### Typical workflow

1. Run `dnfz` and start typing part of a package name.
2. Move through the results with the arrow keys. The pane on the right shows the `dnf info` for the highlighted package.
3. Press `Tab` on each package you want.
4. Press `Enter` to install them, or `Ctrl-X` to remove them.
5. Confirm the `sudo dnf` prompt. dnfz then updates the installed markers.

## Key bindings

| Key | Action |
|---|---|
| *Type* | Fuzzy-search package names |
| `↑` / `↓` | Move through the results |
| `Tab` / `Shift-Tab` | Mark or unmark packages (you can mark several) |
| `Enter` | `sudo dnf install` the marked packages, or the highlighted one |
| `Ctrl-X` | `sudo dnf remove` the marked packages, or the highlighted one |
| `Ctrl-L` | Show the package's file list in the right pane |
| `Ctrl-P` | Show or hide the right pane |
| `Esc` / `Ctrl-C` | Quit without changing anything |

When you move to another package, the right pane goes back to showing `dnf info`.

## How it works

```text
dnf repoquery ──▶ ~/.cache/dnfz/packages.tsv ──▶ fzf ──▶ sudo dnf install / remove
(installed + latest available)  (rebuilt daily)      (dnf info -C in the right pane)
```

- **Saved list.** dnfz writes every package to `~/.cache/dnfz/packages.tsv`, or to `$XDG_CACHE_HOME/dnfz/` if that variable is set. The file has one line per package with its name, version, repository and description. It is rebuilt automatically when it is more than a day old, when you pass `-r`, and after each successful install or removal.
- **No duplicates.** Packages are queried with `--latest-limit=1` and `--arch=<your arch>,noarch`, and dnfz drops any repeated names.
- **Offline right pane.** `dnf info` and the file list run with `-C`, so they read your local copy of the repository data and don't use the network.
- **Name-only search.** fzf displays and matches only the package name. The other fields stay in the file for the right pane.

## Troubleshooting

<details>
<summary><strong><code>dnfz: fzf not found</code></strong></summary>

Install fzf with `sudo dnf install fzf`, then run `dnfz` again.
</details>

<details>
<summary><strong>A package I know exists doesn't appear</strong></summary>

The saved list may be out of date. Run `dnfz -r` to refresh the dnf metadata and rebuild it. Packages installed from a repository that is no longer enabled won't appear in the list.
</details>

<details>
<summary><strong>The right pane is empty</strong></summary>

The right pane reads only your local copy of the repository data. Run `dnfz -r` (or `sudo dnf makecache`) to download it.
</details>

<details>
<summary><strong>Search doesn't match package descriptions</strong></summary>

This is intended, to keep the results tidy. dnfz searches package names only. Descriptions appear in the right pane.
</details>

---

<div align="center">
<sub>Created in <a href="https://t3.codes">T3 Code</a>.</sub>
</div>
