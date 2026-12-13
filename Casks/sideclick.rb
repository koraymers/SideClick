cask "sideclick" do
  version "1.0.1"
  sha256 "004f72c07802642f1ae377313619f734adcaafde5ce1bd8b0ca1459d3938ff99"

  url "https://github.com/koraymers/SideClick/releases/download/v#{version}/SideClick-#{version}.dmg"
  name "SideClick"
  desc "Bind custom keyboard shortcuts and macOS system actions to extra mouse buttons"
  homepage "https://github.com/koraymers/SideClick"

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
