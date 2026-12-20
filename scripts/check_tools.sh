#!/usr/bin/env bash
# Checks for every TOOL (program) this skill needs and installs the latest
# version of anything missing. Safe to re-run — it skips anything already
# present. Prints a final status table so the caller knows what's usable.
#
# This script only handles tools/programs. The two fuzzing WORDLISTS
# (raft-large-directories.txt, api-endpoints.txt) are a separate concern —
# see scripts/check_wordlists.sh, which is run later, only once the user
# has approved fuzzing in Step 7.

set -uo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

declare -A STATUS

have() { command -v "$1" >/dev/null 2>&1; }

install_go() {
  if have go; then return 0; fi
  echo "Go toolchain not found — installing it now so the Go-based tools can be installed..."

  local arch os version tarball install_dir
  case "$(uname -m)" in
    x86_64|amd64)  arch="amd64" ;;
    aarch64|arm64) arch="arm64" ;;
    *)             arch="amd64" ;;
  esac
  os="$(uname -s | tr '[:upper:]' '[:lower:]')"

  # Ask go.dev for the current stable version; fall back to a known-good
  # version if that lookup itself fails (e.g. no network to go.dev yet).
  version="$(curl -fsSL https://go.dev/VERSION?m=text 2>/dev/null | head -n1)"
  [ -z "$version" ] && version="go1.23.4"

  tarball="${version}.${os}-${arch}.tar.gz"
  install_dir="$HOME/.local/go-sdk"
  mkdir -p "$install_dir"

  if curl -fsSL -o "/tmp/$tarball" "https://go.dev/dl/$tarball" >/tmp/go_install.log 2>&1; then
    rm -rf "${install_dir:?}/go"
    if tar -C "$install_dir" -xzf "/tmp/$tarball" >>/tmp/go_install.log 2>&1; then
      export PATH="$PATH:$install_dir/go/bin:$HOME/go/bin"
    fi
  fi

  if have go; then
    STATUS["go"]="installed just now (user-local, no sudo needed) at $install_dir/go/bin — add this to your shell's PATH to persist it across sessions"
    return 0
  fi

  STATUS["go"]="FAILED to install (see /tmp/go_install.log) — Go-based tools (gau, waybackurls, katana, gf, gobuster, anew, httpx) will be skipped"
  return 1
}

# Kept as the old name so the rest of the script reads the same; it now
# installs Go rather than just checking for it.
ensure_go() { install_go; }

install_go_tool() {
  local name="$1" pkg="$2"
  if have "$name"; then
    STATUS["$name"]="already installed ($(command -v "$name"))"
    return
  fi
  if ensure_go; then
    if go install "$pkg@latest" >/tmp/${name}_install.log 2>&1; then
      export PATH="$PATH:$(go env GOPATH 2>/dev/null)/bin:$HOME/go/bin"
      if have "$name"; then
        STATUS["$name"]="installed just now via go install"
      else
        STATUS["$name"]="go install succeeded but binary not on PATH — check GOPATH/bin"
      fi
    else
      STATUS["$name"]="FAILED to install (see /tmp/${name}_install.log)"
    fi
  else
    STATUS["$name"]="skipped (Go toolchain could not be installed — see the \"go\" status line above)"
  fi
}

install_pip_tool() {
  local name="$1" pkg="$2"
  if have "$name"; then
    STATUS["$name"]="already installed ($(command -v "$name"))"
    return
  fi
  if pip install --user --upgrade "$pkg" >/tmp/${name}_install.log 2>&1 \
     || pip3 install --user --upgrade "$pkg" >/tmp/${name}_install.log 2>&1; then
    STATUS["$name"]="installed just now via pip"
  else
    STATUS["$name"]="FAILED to install (see /tmp/${name}_install.log)"
  fi
}

### Go-based tools
install_go_tool gau       "github.com/lc/gau/v2/cmd/gau"
install_go_tool waybackurls "github.com/tomnomnom/waybackurls"
install_go_tool katana    "github.com/projectdiscovery/katana/cmd/katana"
install_go_tool gf        "github.com/tomnomnom/gf"
install_go_tool gobuster  "github.com/OJ/gobuster/v3"
install_go_tool anew     "github.com/tomnomnom/anew"
install_go_tool httpx    "github.com/projectdiscovery/httpx/cmd/httpx"

### gf patterns (needed for gf to be useful, not just installed)
if have gf && [ ! -d "$HOME/.gf" ]; then
  git clone --depth 1 https://github.com/1ndianl33t/Gf-Patterns "$HOME/.gf_patterns_tmp" >/tmp/gf_patterns_install.log 2>&1 \
    && mkdir -p "$HOME/.gf" && cp "$HOME/.gf_patterns_tmp"/*.json "$HOME/.gf/" \
    && rm -rf "$HOME/.gf_patterns_tmp"
  if [ -d "$HOME/.gf" ] && [ -n "$(ls -A "$HOME/.gf" 2>/dev/null)" ]; then
    STATUS["gf-patterns"]="installed just now"
  else
    STATUS["gf-patterns"]="FAILED to install (see /tmp/gf_patterns_install.log)"
  fi
else
  STATUS["gf-patterns"]="already present or gf unavailable"
fi

### Python-based tools
install_pip_tool arjun "arjun"
install_pip_tool whatweb "whatweb" || true  # whatweb is actually Ruby; see below

### whatweb is a Ruby tool, not pip — fix properly
if have whatweb; then
  STATUS["whatweb"]="already installed ($(command -v whatweb))"
elif have gem; then
  if gem install --user-install whatweb >/tmp/whatweb_install.log 2>&1; then
    STATUS["whatweb"]="installed just now via gem"
  else
    STATUS["whatweb"]="FAILED to install via gem (see /tmp/whatweb_install.log) — curl-based fingerprinting will still run"
  fi
else
  STATUS["whatweb"]="skipped (no gem/ruby) — curl-based fingerprinting will still run"
fi

### LinkFinder — not on pip, clone the repo
LINKFINDER_DIR="$SKILL_DIR/vendor/LinkFinder"
if [ -f "$LINKFINDER_DIR/linkfinder.py" ]; then
  STATUS["LinkFinder"]="already present ($LINKFINDER_DIR)"
else
  mkdir -p "$SKILL_DIR/vendor"
  if git clone --depth 1 https://github.com/GerbenJavado/LinkFinder.git "$LINKFINDER_DIR" >/tmp/linkfinder_install.log 2>&1; then
    pip install --user -r "$LINKFINDER_DIR/requirements.txt" >>/tmp/linkfinder_install.log 2>&1
    STATUS["LinkFinder"]="cloned and deps installed just now"
  else
    STATUS["LinkFinder"]="FAILED to clone (see /tmp/linkfinder_install.log)"
  fi
fi

### Wappalyzer CLI (best-effort — fine to skip, curl/header checks cover fallback)
if have wappalyzer; then
  STATUS["wappalyzer"]="already installed"
elif have npm; then
  if npm install -g wappalyzer >/tmp/wappalyzer_install.log 2>&1; then
    STATUS["wappalyzer"]="installed just now via npm"
  else
    STATUS["wappalyzer"]="FAILED to install via npm — will rely on curl/header fingerprinting instead"
  fi
else
  STATUS["wappalyzer"]="skipped (no npm) — will rely on curl/header fingerprinting instead"
fi

echo ""
echo "===== Tool status ====="
for k in "${!STATUS[@]}"; do
  printf "%-28s %s\n" "$k" "${STATUS[$k]}"
done
echo "========================"
echo ""
echo "Anything marked FAILED or skipped means that step in SKILL.md should be"
echo "noted as skipped in the final summary rather than silently omitted."
echo ""
echo "Note: fuzzing wordlists are handled separately by check_wordlists.sh,"
echo "run only after the user approves fuzzing in Step 7."
