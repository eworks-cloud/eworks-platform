#!/usr/bin/env bash
# =============================================================================
# install-claude-mem.sh
# Installs and configures claude-mem with the AIOX mode.
# Idempotent — safe to run multiple times.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
CLAUDE_MEM_DIR="${HOME}/.claude-mem"
MODES_DIR="${CLAUDE_MEM_DIR}/modes"
SETTINGS_FILE="${CLAUDE_MEM_DIR}/settings.json"
AIOX_MODE_SRC="${SCRIPT_DIR}/modes/aiox.json"

echo "=========================================="
echo "  claude-mem AIOX Integration Installer"
echo "=========================================="
echo ""

# ---------------------------------------------------------------------------
# Step 1: Install claude-mem (npx claude-mem install)
# ---------------------------------------------------------------------------
echo "→ Installing claude-mem via npx..."

if [[ -d "${CLAUDE_MEM_DIR}" ]]; then
  echo "  ℹ️  ~/.claude-mem already exists — re-running install to ensure up to date."
fi

npx claude-mem install

echo "  ✅ claude-mem installed."

# ---------------------------------------------------------------------------
# Step 2: Copy AIOX mode config
# ---------------------------------------------------------------------------
echo ""
echo "→ Installing AIOX mode config..."

if [[ ! -f "${AIOX_MODE_SRC}" ]]; then
  echo "  ⚠️  Warning: ${AIOX_MODE_SRC} not found — skipping mode copy."
  echo "     Create vendor/claude-mem-config/modes/aiox.json to enable the AIOX mode."
else
  mkdir -p "${MODES_DIR}"
  cp "${AIOX_MODE_SRC}" "${MODES_DIR}/aiox.json"
  echo "  ✅ Copied aiox.json → ${MODES_DIR}/aiox.json"
fi

# ---------------------------------------------------------------------------
# Step 3: Set CLAUDE_MEM_MODE=aiox in ~/.claude-mem/settings.json
# ---------------------------------------------------------------------------
echo ""
echo "→ Configuring CLAUDE_MEM_MODE=aiox in settings.json..."

# Ensure settings.json exists with at minimum an empty object
if [[ ! -f "${SETTINGS_FILE}" ]]; then
  echo "{}" > "${SETTINGS_FILE}"
fi

# Prefer jq, then node, then python3
if command -v jq &>/dev/null; then
  TMP_FILE="$(mktemp)"
  jq '.CLAUDE_MEM_MODE = "aiox"' "${SETTINGS_FILE}" > "${TMP_FILE}"
  mv "${TMP_FILE}" "${SETTINGS_FILE}"
  echo "  ✅ Updated settings.json via jq."

elif command -v node &>/dev/null; then
  node -e "
    const fs = require('fs');
    const p = '${SETTINGS_FILE}';
    let cfg = {};
    try { cfg = JSON.parse(fs.readFileSync(p, 'utf8')); } catch(e) {}
    cfg['CLAUDE_MEM_MODE'] = 'aiox';
    fs.writeFileSync(p, JSON.stringify(cfg, null, 2) + '\n');
    console.log('  ✅ Updated settings.json via node.');
  "

elif command -v python3 &>/dev/null; then
  python3 - "${SETTINGS_FILE}" <<'EOF'
import sys, json, pathlib
p = pathlib.Path(sys.argv[1])
try:
    cfg = json.loads(p.read_text())
except Exception:
    cfg = {}
cfg['CLAUDE_MEM_MODE'] = 'aiox'
p.write_text(json.dumps(cfg, indent=2) + '\n')
print('  ✅ Updated settings.json via python3.')
EOF

else
  echo "  ⚠️  Could not find jq, node, or python3 to update settings.json."
  echo "     Please manually set CLAUDE_MEM_MODE=aiox in ${SETTINGS_FILE}"
fi

# ---------------------------------------------------------------------------
# Done
# ---------------------------------------------------------------------------
echo ""
echo "=========================================="
echo "  🎉  claude-mem AIOX setup complete!"
echo "=========================================="
echo ""
echo "Next steps:"
echo "  1. Add the following env vars to your shell profile (~/.bashrc, ~/.zshrc, etc.):"
echo "       export CLAUDE_MEM_MODE=aiox"
echo "       export CLAUDE_MEM_CONTEXT_OBSERVATIONS=60"
echo "       export CLAUDE_MEM_SEMANTIC_INJECT=true"
echo "       export CLAUDE_MEM_TIER_ROUTING_ENABLED=true"
echo ""
echo "  2. Reload your shell:  source ~/.zshrc  (or ~/.bashrc)"
echo ""
echo "  3. Verify installation:  npx claude-mem status"
echo ""
echo "  4. See docs/integrations/claude-mem.md for full AIOX usage guide."
echo ""
