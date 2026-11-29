#!/usr/bin/env bash
# Checks template application in a private Obsidian instance next to the one you have open.
# The CLI finds the app through $HOME/.obsidian-cli.sock, so a private HOME and --user-data-dir give a private app.
set -euo pipefail
cd "$(dirname "$0")/.."

# macOS caps a socket path at 104 bytes, so keep the private HOME short.
root=$(mktemp -d /tmp/obsidian-test.XXXXXX)
vault=$root/test-vault
mkdir -p "$root/userdata" "$root/Library"
# Without a keychain, Obsidian opens a "Keychain Not Found" dialog that blocks the CLI.
ln -s "$HOME/Library/Keychains" "$root/Library/Keychains"
cp -RL test-vault "$vault"
# With no plugins listed, Obsidian skips the "Do you trust the author of this vault?" dialog.
rm "$vault/.obsidian/community-plugins.json"
cat > "$vault/.obsidian/plugins/default-template/data.json" <<'EOF'
{
  "defaultTemplate": "Templates/Default.md",
  "folderTemplates": {
    "Projects": "Templates/Project.md",
    "Projects/ClientA": "Templates/ClientA.md",
    "Projects/*/People": "Templates/Folder.md",
    "Archive/**": "Templates/Project.md",
    "Archive/2026": "Templates/ClientA.md"
  },
  "ignorePaths": ["Ignored"]
}
EOF
echo "{\"vaults\":{\"test\":{\"path\":\"$vault\",\"open\":true}},\"cli\":true}" > "$root/userdata/obsidian.json"

open -g -n -a Obsidian --env "HOME=$root" --args --user-data-dir="$root/userdata"
trap 'pkill -f -- "--user-data-dir=$root/userdata"; sleep 1; rm -rf "$root"' EXIT
obs() { HOME=$root /Applications/Obsidian.app/Contents/MacOS/obsidian-cli vault=test-vault "$@"; }

until [ "$(obs eval code='app.workspace.layoutReady' 2> /dev/null)" = "=> true" ]; do sleep 1; done
# plugin:enable returns before the plugin loads, so await it in eval.
obs eval code="(async () => { await app.plugins.setEnable(true); await app.plugins.enablePluginAndSave('default-template') })()" > /dev/null

failed=0
# Compares the first line only, because Default.md and Folder.md print {{time}} below it.
check() {
	obs create path="$1" > /dev/null
	sleep 1
	got=$(obs read path="$1" | head -n 1)
	if [ "$got" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1: want '$2', got '$got'"; failed=1; fi
}
today=$(date +%F)
check Root.md "# Root"
check Projects/Project.md "Proejct template with $today"
check Projects/ClientB/Inherit.md "Proejct template with $today"
check Projects/ClientA/Override.md "ClientA template with $today"
check Projects/ClientB/People/Bob.md "# Bob (Folder Template)"
check Archive/2026/01/Jan.md "ClientA template with $today"
check Ignored/Skip.md ""

[ "$(obs dev:errors)" = "No errors captured." ] || { obs dev:errors; failed=1; }
exit $failed
