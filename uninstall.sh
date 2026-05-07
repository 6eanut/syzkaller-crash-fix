#!/bin/bash
#
# uninstall.sh — Remove syzkaller-crash-fix skill from Claude Code
#
# Removes the skill directory and command file from ~/.claude/.
# Your project source files under syzkaller-crash-fix/ are NOT affected.
#
# Usage:
#   ./uninstall.sh          # Interactive (prompts before removing)
#   ./uninstall.sh --yes    # Non-interactive (removes without prompting)
#   ./uninstall.sh --help   # Show this help message
#

set -euo pipefail

SKILL_NAME="syzkaller-crash-fix"
SKILL_DIR="${HOME}/.claude/skills/${SKILL_NAME}"
COMMAND_FILE="${HOME}/.claude/commands/${SKILL_NAME}.md"

YES=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --yes|-y) YES=true; shift ;;
        --help|-h)
            sed -n '/^#$/q; /^#/s/^# \?//p' "$0"
            exit 0
            ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
done

# ── Nothing to remove? ────────────────────────────────────────────────────────

if [ ! -d "$SKILL_DIR" ] && [ ! -f "$COMMAND_FILE" ]; then
    echo "Nothing to uninstall — ${SKILL_NAME} is not installed."
    exit 0
fi

# ── Confirmation ──────────────────────────────────────────────────────────────

cat <<EOF
The following will be REMOVED:
  ${SKILL_DIR}/
  ${COMMAND_FILE}

EOF

if [ "$YES" = false ]; then
    read -rp "Proceed? [y/N] " REPLY
    case "$REPLY" in
        [yY]|[yY][eE][sS]) ;;
        *) echo "Aborted."; exit 1 ;;
    esac
fi

# ── Remove ────────────────────────────────────────────────────────────────────

if [ -d "$SKILL_DIR" ]; then
    rm -rf "$SKILL_DIR"
    echo "Removed: ${SKILL_DIR}/"
fi

if [ -f "$COMMAND_FILE" ]; then
    rm -f "$COMMAND_FILE"
    echo "Removed: ${COMMAND_FILE}"
fi

echo ""
echo " ${SKILL_NAME} uninstalled successfully."
echo " Source files under $(pwd) are preserved."
