# Homebrew Formula for `osm-cli` (synced to `open-secret-manager/homebrew-tap` at
# `Formula/osm-cli.rb`). Every SHA-256 below matches the 2-of-2 signed
# `release-manifest.json` and `SHA256SUMS` of `cli-v0.2.0`.
class OsmCli < Formula
  desc "Read-only CLI and secret-env runner for Open Secret Manager vaults"
  homepage "https://github.com/open-secret-manager/open-secret-manager"
  version "0.2.0"
  license "GPL-3.0-only"

  livecheck do
    url :stable
    regex(/^cli-v(\d+(?:\.\d+)+)$/i)
    strategy :github_releases
  end

  on_macos do
    on_arm do
      url "https://github.com/open-secret-manager/open-secret-manager/releases/download/cli-v#{version}/osm-cli-#{version}-macos-arm64.tar.gz"
      sha256 "3e97cedb827c31a4afad786bb8f5f7ba9d5d099b6d8fa6d10084957562afbcdc"
    end

    on_intel do
      url "https://github.com/open-secret-manager/open-secret-manager/releases/download/cli-v#{version}/osm-cli-#{version}-macos-x64.tar.gz"
      sha256 "001679d221fe99e77d72a061afd64aa7109d9a8f74b53839b4016453cd70c3dc"
    end
  end

  on_linux do
    on_arm do
      url "https://github.com/open-secret-manager/open-secret-manager/releases/download/cli-v#{version}/osm-cli-#{version}-linux-arm64.tar.gz"
      sha256 "5b9dd1efb39421c081469e2fac021775477ac76840d0a0a3954028e45ef50f6b"
    end

    on_intel do
      url "https://github.com/open-secret-manager/open-secret-manager/releases/download/cli-v#{version}/osm-cli-#{version}-linux-x64.tar.gz"
      sha256 "9815bc2be07191cbe4df0bc6d943b240591d25ad3079124fbbad7c128c2517e8"
    end
  end

  def install
    bin.install "osm-cli"
    generate_completions_from_executable(bin/"osm-cli", "completions")
  end

  test do
    assert_match "osm-cli #{version}", shell_output("#{bin}/osm-cli --version")
    assert_match "verify-backup", shell_output("#{bin}/osm-cli completions bash")
    assert_match "#compdef osm-cli", shell_output("#{bin}/osm-cli completions zsh")
    assert_match "complete -c osm-cli", shell_output("#{bin}/osm-cli completions fish")
  end
end
