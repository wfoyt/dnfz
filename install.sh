#!/usr/bin/env bash
# install.sh - install or uninstall dnfz (and fzf if needed).
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/wfoyt/dnfz/main/install.sh | bash
#   ./install.sh [--system] [--dir DIR] [--uninstall] [-h]
set -euo pipefail

main() {
  local repo="${DNFZ_REPO:-wfoyt/dnfz}"
  local ref="${DNFZ_REF:-main}"
  local install_dir="${DNFZ_INSTALL_DIR:-}"
  local dir_set=0
  local system=0
  local uninstall=0

  usage() {
    cat <<'EOF'
Usage: install.sh [OPTIONS]

Install or uninstall dnfz (and install fzf via dnf if missing).

Options:
  -s, --system      Install to /usr/local/bin (for all users, uses sudo)
  -d, --dir DIR     Install to DIR (default: ~/.local/bin)
  -u, --uninstall   Remove dnfz and its cache
  -h, --help        Show this help message
EOF
  }

  has_cmd() {
    local p
    p="$(type -P -- "$1" 2>/dev/null)" || return 1
    [[ -n "$p" && -x "$p" && ! -d "$p" ]]
  }

  fish_quote() {
    local s="$1"
    if [[ "$s" =~ ^[a-zA-Z0-9_./:@%+=,-]+$ ]]; then
      printf '%s' "$s"
    else
      s="${s//\\/\\\\}"
      s="${s//\'/\\\'}"
      printf "'%s'" "$s"
    fi
  }

  fzf_version_check() {
    local ver major minor
    ver="$(fzf --version 2>/dev/null)" || return 0
    ver="${ver%% *}"
    IFS='.' read -r major minor _ <<<"$ver"
    if [[ "${major:-}" =~ ^[0-9]+$ && "${minor:-}" =~ ^[0-9]+$ ]]; then
      if (( major == 0 && minor < 37 )); then
        echo ""
        echo "Note: dnfz requires fzf 0.37 or later (found $ver). Consider upgrading fzf:"
        echo "  sudo dnf upgrade fzf"
      fi
    fi
  }

  while [[ $# -gt 0 ]]; do
    case "$1" in
      -s|--system)
        system=1
        shift
        ;;
      -d|--dir)
        if [[ $# -lt 2 || -z "$2" || "$2" == -* ]]; then
          echo "install.sh: --dir requires a directory argument (use --dir=... for names starting with '-')" >&2
          exit 2
        fi
        install_dir="$2"
        dir_set=1
        shift 2
        ;;
      --dir=*)
        install_dir="${1#*=}"
        if [[ -z "$install_dir" ]]; then
          echo "install.sh: --dir requires a directory argument" >&2
          exit 2
        fi
        dir_set=1
        shift
        ;;
      -u|--uninstall)
        uninstall=1
        shift
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      *)
        echo "install.sh: unknown option '$1' (try -h)" >&2
        exit 2
        ;;
    esac
  done

  if [[ $system -eq 1 && $dir_set -eq 0 ]]; then
    install_dir="/usr/local/bin"
  elif [[ -z "$install_dir" ]]; then
    if [[ -z "${HOME:-}" ]]; then
      echo "install.sh: HOME is not set; pass --dir DIR" >&2
      exit 1
    fi
    install_dir="$HOME/.local/bin"
  fi

  # Strip trailing slashes unless install_dir is root "/".
  while [[ "$install_dir" != "/" && "$install_dir" == */ ]]; do
    install_dir="${install_dir%/}"
  done

  local target
  if [[ "$install_dir" == "/" ]]; then
    target="/dnfz"
  else
    target="$install_dir/dnfz"
  fi

  local cache_dir=""
  if [[ -n "${XDG_CACHE_HOME:-}" ]]; then
    cache_dir="$XDG_CACHE_HOME/dnfz"
  elif [[ -n "${HOME:-}" ]]; then
    cache_dir="$HOME/.cache/dnfz"
  fi

  run_privileged() {
    if [[ $EUID -eq 0 ]]; then
      "$@" </dev/null
    else
      if ! has_cmd sudo; then
        echo "install.sh: sudo is required for: $*" >&2
        exit 1
      fi
      sudo "$@" </dev/null
    fi
  }

  run_as_needed() {
    if [[ $system -eq 1 && $EUID -ne 0 ]]; then
      run_privileged "$@"
    else
      "$@"
    fi
  }

  if [[ $uninstall -eq 1 ]]; then
    if [[ -d "$target" && ! -L "$target" ]]; then
      echo "install.sh: refusing to remove directory '$target'" >&2
      exit 1
    fi
    if [[ -e "$target" || -L "$target" ]]; then
      run_as_needed rm -f -- "$target"
      echo "Removed $target"
    else
      echo "dnfz not found at $target"
    fi
    if [[ -n "$cache_dir" && -d "$cache_dir" ]]; then
      rm -rf -- "$cache_dir"
      echo "Removed cache at $cache_dir"
    fi
    exit 0
  fi

  if [[ -d "$target" ]]; then
    echo "install.sh: target '$target' is a directory (or symlink to a directory)" >&2
    exit 1
  fi

  tmp=""
  cleanup() {
    if [[ -n "${tmp:-}" ]]; then
      rm -f -- "$tmp"
    fi
  }
  trap cleanup EXIT

  local script_dir=""
  if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
    script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
  fi

  local src
  if [[ -n "$script_dir" && -f "$script_dir/dnfz" && -z "${DNFZ_REF:-}" && -z "${DNFZ_REPO:-}" ]]; then
    src="$script_dir/dnfz"
  else
    local url="https://raw.githubusercontent.com/${repo}/${ref}/dnfz"
    tmp="$(mktemp)"
    echo "Downloading dnfz from ${url}..."
    if has_cmd curl; then
      curl -fsSL "$url" -o "$tmp"
    elif has_cmd wget; then
      wget -qO "$tmp" "$url"
    else
      echo "install.sh: curl or wget is required to download dnfz" >&2
      exit 1
    fi

    local first_line=""
    IFS= read -r first_line < "$tmp" || first_line=""
    if [[ ! -s "$tmp" || "$first_line" != "#!/usr/bin/env bash" ]] \
      || ! grep -Fq 'if sudo dnf "$action"' "$tmp" \
      || ! bash -n "$tmp" 2>/dev/null; then
      echo "install.sh: downloaded file does not look like a complete, valid dnfz script" >&2
      exit 1
    fi
    src="$tmp"
  fi

  if ! has_cmd fzf; then
    if ! has_cmd dnf; then
      echo "install.sh: fzf is required, but dnf was not found to install it" >&2
      exit 1
    fi
    echo "Installing fzf with dnf..."
    run_privileged dnf install -y fzf
    hash -r
    if ! has_cmd fzf; then
      echo "install.sh: fzf installation completed, but fzf was still not found on PATH" >&2
      exit 1
    fi
  fi

  run_as_needed mkdir -p -- "$install_dir"
  run_as_needed install -T -m 755 -- "$src" "$target"
  echo "Installed dnfz to $target"

  local abs_dir="$install_dir"
  if [[ -d "$install_dir" ]]; then
    abs_dir="$(cd -- "$install_dir" && pwd)"
  fi

  case ":$PATH:" in
    *":$abs_dir:"*|*":$install_dir:"*) ;;
    *)
      case "${SHELL:-}" in
        */fish)
          echo ""
          echo "Note: $abs_dir is not in your PATH. Add it in fish with:"
          printf '  fish_add_path %s\n' "$(fish_quote "$abs_dir")"
          ;;
        *)
          echo ""
          echo "Note: $abs_dir is not in your PATH. Add this to your shell config:"
          printf '  export PATH=%q:"$PATH"\n' "$abs_dir"
          ;;
      esac
      ;;
  esac

  fzf_version_check

  if ! has_cmd dnf; then
    echo ""
    echo "Note: dnf was not found on your PATH; dnfz requires dnf."
  fi
}

{
  main "$@"
}
