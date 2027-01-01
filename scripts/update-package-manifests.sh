#!/bin/sh
# SPDX-FileCopyrightText: 2026 Open Secret Manager contributors
# SPDX-License-Identifier: GPL-3.0-only
# Updates the Homebrew Cask, WinGet manifests, and (when Linux checksums are
# passed) the AUR PKGBUILD/.SRCINFO templates for a desktop release from its
# version and SHA-256 checksums.
#
#   scripts/update-package-manifests.sh <version> <macos-arm64-sha256> <windows-x64-sha256> [linux-amd64-deb-sha256 [source-tarball-sha256]]
set -eu
cd "$(dirname "$0")/.."

if [ "$#" -lt 3 ] || [ "$#" -gt 5 ]; then
    echo "usage: $0 <version> <macos-arm64-sha256> <windows-x64-sha256> [linux-amd64-deb-sha256 [source-tarball-sha256]]" >&2
    exit 2
fi

version=$1
macos_sha=$(printf '%s' "$2" | tr '[:upper:]' '[:lower:]')
win_sha=$(printf '%s' "$3" | tr '[:lower:]' '[:upper:]')
linux_deb_sha=""
src_tar_sha=""
if [ "$#" -ge 4 ] && [ -n "$4" ]; then
    linux_deb_sha=$(printf '%s' "$4" | tr '[:upper:]' '[:lower:]')
fi
if [ "$#" -ge 5 ] && [ -n "$5" ]; then
    src_tar_sha=$(printf '%s' "$5" | tr '[:upper:]' '[:lower:]')
fi

validate_sha256_lower() {
    case "$1" in
        *[!0-9a-f]*) echo "invalid $2 SHA-256: $1" >&2; exit 2 ;;
    esac
    [ "${#1}" -eq 64 ] || { echo "$2 SHA-256 must be 64 hex chars" >&2; exit 2; }
}

case "$version" in
    *[!0-9.]*|""|.*|*.) echo "invalid version: $version" >&2; exit 2 ;;
esac
validate_sha256_lower "$macos_sha" "macOS"
case "$win_sha" in
    *[!0-9A-F]*) echo "invalid Windows SHA-256: $3" >&2; exit 2 ;;
esac
[ "${#win_sha}" -eq 64 ] || { echo "Windows SHA-256 must be 64 hex chars" >&2; exit 2; }
[ -z "$linux_deb_sha" ] || validate_sha256_lower "$linux_deb_sha" "Linux .deb"
[ -z "$src_tar_sha" ] || validate_sha256_lower "$src_tar_sha" "source tarball"

cat > packaging/homebrew/open-secret-manager.rb <<EOF
cask "open-secret-manager" do
  arch arm: "arm64"

  version "$version"
  sha256 "$macos_sha"

  url "https://github.com/open-secret-manager/open-secret-manager/releases/download/desktop-v#{version}/Open-Secret-Manager-#{version}-macos-#{arch}.dmg"
  name "Open Secret Manager"
  desc "Owner-controlled, peer-to-peer password manager with no account or server"
  homepage "https://github.com/open-secret-manager/open-secret-manager"

  livecheck do
    url :url
    regex(/^desktop-v(\d+(?:\.\d+)+)$/i)
    strategy :github_releases
  end

  depends_on arch: :arm64
  depends_on macos: :sonoma

  # \`auto_updates\` is intentionally omitted: per ADR-0003 the app never
  # self-updates silently, and Homebrew-installed copies direct owners to
  # \`brew upgrade --cask open-secret-manager\` so Caskroom stays in sync.
  app "Open Secret Manager.app"

  caveats <<~EOS
    Open Secret Manager is signed ad hoc and not notarized.
    On first launch macOS may refuse to open it; choose "Open Anyway" in
    System Settings -> Privacy & Security.
  EOS

  # \`~/Library/Application Support/OpenSecretManager\` stores the local encrypted
  # vault, settings, and staged updates (preserved across normal \`brew uninstall\`
  # and \`brew upgrade\`; deleted only when explicitly running \`--zap\`).
  zap trash: [
    "~/Library/Application Support/OpenSecretManager",
    "~/Library/Application Support/org.opensecretmanager.desktop",
    "~/Library/Caches/org.opensecretmanager.desktop",
    "~/Library/WebKit/org.opensecretmanager.desktop",
  ]
end
EOF

winget_dir="packaging/winget/manifests/t/tksuns12/OpenSecretManager/$version"
mkdir -p "$winget_dir"
release_date=$(date -u +%Y-%m-%d)

cat > "$winget_dir/tksuns12.OpenSecretManager.yaml" <<EOF
# yaml-language-server: \$schema=https://aka.ms/winget-manifest.version.1.28.0.schema.json

PackageIdentifier: tksuns12.OpenSecretManager
PackageVersion: $version
DefaultLocale: en-US
ManifestType: version
ManifestVersion: 1.28.0
EOF

cat > "$winget_dir/tksuns12.OpenSecretManager.installer.yaml" <<EOF
# yaml-language-server: \$schema=https://aka.ms/winget-manifest.installer.1.28.0.schema.json

PackageIdentifier: tksuns12.OpenSecretManager
PackageVersion: $version
InstallerType: nullsoft
Scope: user
InstallModes:
- interactive
- silent
InstallerSwitches:
  Silent: /S
UpgradeBehavior: install
ReleaseDate: $release_date
Installers:
- Architecture: x64
  InstallerUrl: https://github.com/open-secret-manager/open-secret-manager/releases/download/desktop-v$version/Open-Secret-Manager-$version-windows-x64-setup.exe
  InstallerSha256: $win_sha
ManifestType: installer
ManifestVersion: 1.28.0
EOF

cat > "$winget_dir/tksuns12.OpenSecretManager.locale.en-US.yaml" <<EOF
# yaml-language-server: \$schema=https://aka.ms/winget-manifest.defaultLocale.1.28.0.schema.json

PackageIdentifier: tksuns12.OpenSecretManager
PackageVersion: $version
PackageLocale: en-US
Publisher: Open Secret Manager contributors
PublisherUrl: https://github.com/open-secret-manager/open-secret-manager
PublisherSupportUrl: https://github.com/open-secret-manager/open-secret-manager/issues
PrivacyUrl: https://github.com/open-secret-manager/open-secret-manager/blob/main/PRIVACY.md
PackageName: Open Secret Manager
PackageUrl: https://github.com/open-secret-manager/open-secret-manager
License: GPL-3.0-only
LicenseUrl: https://github.com/open-secret-manager/open-secret-manager/blob/main/LICENSE
Copyright: Copyright (c) 2026 Open Secret Manager contributors
ShortDescription: Owner-controlled, peer-to-peer password manager with no account or server
Description: >-
  Open Secret Manager is an owner-controlled, peer-to-peer password manager for
  computers and phones. Every device keeps its own encrypted vault and syncs
  directly with the others over pinned TLS 1.3 or through an owner-run relay.
Tags:
- password-manager
- passwords
- security
- privacy
- passkeys
- totp
- p2p
- offline
ReleaseNotesUrl: https://github.com/open-secret-manager/open-secret-manager/releases/tag/desktop-v$version
InstallationNotes: >-
  Open Secret Manager uses the Microsoft WebView2 Runtime. The installer is
  unsigned; Windows SmartScreen may show a warning on first run.
ManifestType: defaultLocale
ManifestVersion: 1.28.0
EOF

if [ -n "$linux_deb_sha" ]; then
    for f in packaging/aur/open-secret-manager-bin/PKGBUILD packaging/aur/open-secret-manager-bin/.SRCINFO; do
        [ -f "$f" ] || continue
        awk -v ver="$version" -v sha="$linux_deb_sha" -v sq="'" '
            /^pkgver=/ { print "pkgver=" ver; next }
            /^\tpkgver = / { print "\tpkgver = " ver; next }
            /^pkgrel=/ { print "pkgrel=1"; next }
            /^\tpkgrel = / { print "\tpkgrel = 1"; next }
            /^sha256sums=/ { print "sha256sums=(" sq sha sq ")"; next }
            /^\tsha256sums = / { print "\tsha256sums = " sha; next }
            /^\tsource = Open-Secret-Manager-.*-linux-amd64\.deb::/ {
                print "\tsource = Open-Secret-Manager-" ver "-linux-amd64.deb::https://github.com/open-secret-manager/open-secret-manager/releases/download/desktop-v" ver "/Open-Secret-Manager-" ver "-linux-amd64.deb"
                next
            }
            { print }
        ' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
    done
fi

if [ -n "$src_tar_sha" ]; then
    for f in packaging/aur/open-secret-manager/PKGBUILD packaging/aur/open-secret-manager/.SRCINFO; do
        [ -f "$f" ] || continue
        awk -v ver="$version" -v sha="$src_tar_sha" -v sq="'" '
            /^pkgver=/ { print "pkgver=" ver; next }
            /^\tpkgver = / { print "\tpkgver = " ver; next }
            /^pkgrel=/ { print "pkgrel=1"; next }
            /^\tpkgrel = / { print "\tpkgrel = 1"; next }
            /^sha256sums=/ { print "sha256sums=(" sq sha sq ")"; next }
            /^\tsha256sums = / { print "\tsha256sums = " sha; next }
            /^\tsource = open-secret-manager-.*\.tar\.gz::/ {
                print "\tsource = open-secret-manager-" ver ".tar.gz::https://github.com/open-secret-manager/open-secret-manager/archive/refs/tags/desktop-v" ver ".tar.gz"
                next
            }
            { print }
        ' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
    done
fi

echo "Updated package manifests for desktop $version."
