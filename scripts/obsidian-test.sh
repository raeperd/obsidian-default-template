#!/usr/bin/env bash
# Tests template application in test-vault with the Obsidian app. Runs in CI on a self-hosted Mac.
# The Obsidian CLI finds the app through $HOME/.obsidian-cli.sock, so a private HOME starts a second Obsidian
# that the CLI talks to, and the Obsidian already open on the Mac stays untouched.
set -euo pipefail

# macOS caps a socket path at 104 bytes, so the private HOME needs a short path.
home=$(mktemp -d /tmp/obsidian.XXXXXX)
trap 'pkill -f "user-data-dir=$home"; sleep 1; rm -rf "$home"' EXIT
# Without a keychain, Obsidian opens a "Keychain Not Found" dialog that blocks the CLI.
mkdir "$home/Library" && ln -s ~/Library/Keychains "$home/Library/Keychains"
echo "{\"vaults\":{\"ci\":{\"path\":\"$PWD/test-vault\",\"open\":true}},\"cli\":true}" > "$home/obsidian.json"
cat > test-vault/.obsidian/plugins/default-template/data.json <<'JSON'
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
JSON

open -gna Obsidian --env "HOME=$home" --args --user-data-dir="$home"
obs() { HOME=$home /Applications/Obsidian.app/Contents/MacOS/obsidian-cli "$@"; }
until [ "$(obs eval code='app.workspace.layoutReady' 2> /dev/null)" = "=> true" ]; do sleep 1; done
# A new vault starts in restricted mode. Turning it off loads the plugins in community-plugins.json.
obs eval code='app.plugins.setEnable(true)' > /dev/null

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
exit $failed
