#!/usr/bin/env bash
# Checks whether this skill's two fuzzing WORDLIST FILES already exist
# anywhere on the machine, and (only when told to) downloads the current
# SecLists copy of whichever one truly can't be found. This is a separate
# concern from check_tools.sh (which installs PROGRAMS, not data files),
# and only runs in Step 7, after the user has explicitly approved fuzzing.
#
# Three explicit modes, so a human stays in the loop at each decision
# point instead of the script deciding on its own:
#
#   bash check_wordlists.sh             Search only (no sudo, no download).
#                                       Reports FOUND <path> or NOT_FOUND
#                                       for each wordlist.
#
#   bash check_wordlists.sh --allow-sudo
#                                       Re-search with sudo, but ONLY for
#                                       wordlists the plain search above
#                                       reported NOT_FOUND. Pass this only
#                                       after the user has explicitly agreed
#                                       to an elevated-access search.
#
#   bash check_wordlists.sh --download  Fetch the current SecLists copy of
#                                       any wordlist still NOT_FOUND into
#                                       this skill's assets/ folder. Pass
#                                       this only after the user has agreed
#                                       to install that specific wordlist
#                                       (per SKILL.md Step 7 — never as a
#                                       silent substitute for a missing one).
#
# This script never calls sudo or downloads anything unless the matching
# flag is passed — SKILL.md's Step 7 is what decides, via the conversation
# with the user, which mode to run next.

set -uo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ASSETS_DIR="$SKILL_DIR/assets"
mkdir -p "$ASSETS_DIR"

MODE="search"
case "${1:-}" in
  --allow-sudo) MODE="sudo" ;;
  --download)   MODE="download" ;;
  "")           MODE="search" ;;
  *)            echo "Unknown flag: $1 (expected --allow-sudo or --download)"; exit 1 ;;
esac

declare -A WORDLISTS=(
  ["raft-large-directories.txt"]="https://raw.githubusercontent.com/danielmiessler/SecLists/master/Discovery/Web-Content/raft-large-directories.txt"
  ["api-endpoints.txt"]="https://raw.githubusercontent.com/danielmiessler/SecLists/master/Discovery/Web-Content/api/api-endpoints.txt"
)

declare -A RESULT

for name in "${!WORDLISTS[@]}"; do
  url="${WORDLISTS[$name]}"

  case "$MODE" in
    search)
      # Plain machine-wide search, no elevated access. Permission errors on
      # folders we can't read are expected and silently skipped by find —
      # that's normal, not a failure.
      found_path="$(find / -iname "$name" 2>/dev/null | head -n 1)"
      if [ -n "$found_path" ]; then
        RESULT["$name"]="FOUND: $found_path"
      else
        # Also check this skill's own assets/ in case it was downloaded
        # in a previous run.
        if [ -s "$ASSETS_DIR/$name" ]; then
          RESULT["$name"]="FOUND (previously downloaded): $ASSETS_DIR/$name"
        else
          RESULT["$name"]="NOT_FOUND"
        fi
      fi
      ;;

    sudo)
      # Only meant to be run for wordlists the plain search above reported
      # NOT_FOUND -- re-search with sudo now that the user has agreed to it.
      found_path="$(sudo find / -iname "$name" 2>/dev/null | head -n 1)"
      if [ -n "$found_path" ]; then
        RESULT["$name"]="FOUND (via sudo): $found_path"
      else
        RESULT["$name"]="NOT_FOUND (even with sudo)"
      fi
      ;;

    download)
      # Only meant to be run for wordlists still NOT_FOUND after search
      # (and, if used, the sudo re-search) -- fetch the real SecLists copy
      # rather than letting gobuster silently fall back to its own default.
      dest="$ASSETS_DIR/$name"
      if [ -s "$dest" ]; then
        RESULT["$name"]="ALREADY_DOWNLOADED: $dest"
      elif curl -fsSL -o "$dest" "$url" >/tmp/${name}_download.log 2>&1; then
        RESULT["$name"]="DOWNLOADED: $dest"
      else
        RESULT["$name"]="FAILED_TO_DOWNLOAD (see /tmp/${name}_download.log)"
      fi
      ;;
  esac
done

echo ""
echo "===== Wordlist status (mode: $MODE) ====="
for k in "${!RESULT[@]}"; do
  printf "%-32s %s\n" "$k" "${RESULT[$k]}"
done
echo "=========================================="
echo ""
case "$MODE" in
  search)
    echo "For anything NOT_FOUND: ask the user whether to re-run with"
    echo "--allow-sudo (elevated search) or --download (fetch the real"
    echo "SecLists copy) -- never choose on your own, and never silently"
    echo "fall back to gobuster's built-in default wordlist."
    ;;
  sudo)
    echo "For anything still NOT_FOUND (even with sudo): ask the user"
    echo "whether to download the specific SecLists wordlist (--download)"
    echo "or point to a different path -- do not substitute a default list"
    echo "without the user saying so."
    ;;
  download)
    echo "Anything marked FAILED_TO_DOWNLOAD needs the user's attention --"
    echo "ask for an alternative wordlist path, or explicit permission to"
    echo "use gobuster's own default list instead."
    ;;
esac
