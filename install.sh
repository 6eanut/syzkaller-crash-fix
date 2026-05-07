#!/bin/bash
#
# install.sh — Install syzkaller-crash-fix skill for Claude Code
#
# This script copies the skill files to the appropriate locations
# under ~/.claude/ so that Claude Code can discover and use them.
#
# Usage:
#   ./install.sh            # Install (aborts if target files exist)
#   ./install.sh --force    # Install (overwrites existing files)
#   ./install.sh --help     # Show this help message
#

set -euo pipefail

SKILL_SRC="$(cd "$(dirname "$0")" && pwd)"
SKILL_NAME="syzkaller-crash-fix"

SKILL_DIR="${HOME}/.claude/skills/${SKILL_NAME}"
COMMAND_FILE="${HOME}/.claude/commands/${SKILL_NAME}.md"

FORCE=false

# ── Parse flags ──────────────────────────────────────────────────────────────

while [[ $# -gt 0 ]]; do
    case "$1" in
        --force|-f) FORCE=true; shift ;;
        --help|-h)
            sed -n '/^#$/q; /^#/s/^# \?//p' "$0"
            exit 0
            ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
done

# ── Pre-flight checks ────────────────────────────────────────────────────────

if [ ! -f "${SKILL_SRC}/src/SKILL.md" ]; then
    echo "ERROR: src/SKILL.md not found. Run this script from the project root."
    exit 1
fi

if [ ! -f "${SKILL_SRC}/src/commands/${SKILL_NAME}.md" ]; then
    echo "ERROR: src/commands/${SKILL_NAME}.md not found."
    exit 1
fi

# ── Check for existing files ─────────────────────────────────────────────────

EXISTING=()

if [ -d "$SKILL_DIR" ]; then
    EXISTING+=("$SKILL_DIR")
fi
if [ -f "$COMMAND_FILE" ]; then
    EXISTING+=("$COMMAND_FILE")
fi

if [ ${#EXISTING[@]} -gt 0 ] && [ "$FORCE" = false ]; then
    echo "ERROR: The following target(s) already exist. Use --force to overwrite."
    for f in "${EXISTING[@]}"; do echo "  $f"; done
    exit 1
fi

# ── Install ───────────────────────────────────────────────────────────────────

mkdir -p "$SKILL_DIR"

cp "${SKILL_SRC}/src/SKILL.md" "${SKILL_DIR}/SKILL.md"
echo "Installed: ${SKILL_DIR}/SKILL.md"

mkdir -p "${HOME}/.claude/commands"
cp "${SKILL_SRC}/src/commands/${SKILL_NAME}.md" "$COMMAND_FILE"
echo "Installed: $COMMAND_FILE"

echo ""
echo " syzkaller-crash-fix installed successfully!"
echo ""
echo " Usage:"
echo "   In Claude Code, run:"
echo "     /${SKILL_NAME} <kernel_path> <syzkaller_path> <crash_path>"
echo ""
echo " Or manually via the Skill tool:"
echo '     Skill("syzkaller-crash-fix", "/home/user/linux /home/user/syzkaller /home/user/crashes/<hash>/")'
echo ""
