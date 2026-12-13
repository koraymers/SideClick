#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="${1:?Kullanim: update_cask.sh <version> <sha256> [github_owner] [github_repo]}"
SHA256="${2:?Kullanim: update_cask.sh <version> <sha256> [github_owner] [github_repo]}"
GITHUB_OWNER="${3:-koraymers}"
GITHUB_REPO="${4:-SideClick}"
CASK_FILE="${ROOT_DIR}/Casks/sideclick.rb"

cat > "${CASK_FILE}" <<EOF
cask "sideclick" do
  version "${VERSION}"
  sha256 "${SHA256}"

  url "https://github.com/${GITHUB_OWNER}/${GITHUB_REPO}/releases/download/v#{version}/SideClick-#{version}.dmg"
  name "SideClick"
  desc "Bind custom keyboard shortcuts and macOS system actions to extra mouse buttons"
  homepage "https://github.com/${GITHUB_OWNER}/${GITHUB_REPO}"

  depends_on macos: ">= :ventura"
  depends_on arch: :arm64

  app "SideClick.app"

  caveats <<~EOS
    SideClick requires Accessibility and Input Monitoring permissions to remap mouse buttons.
    Because this build is ad-hoc signed, you may need to run:
      xattr -dr com.apple.quarantine "/Applications/SideClick.app"
    or install with:
      brew install --cask --no-quarantine #{token}
  EOS

  zap trash: [
    "~/Library/Application Support/SideClick",
    "~/Library/Preferences/com.sideclick.app.plist",
  ]
end
EOF

echo "==> Homebrew Cask guncellendi: ${CASK_FILE}"
