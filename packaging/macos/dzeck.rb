# Formula Homebrew DZECK.
# BATAS JUJUR: binary native macOS belum ada/terbukti di Mac
# asli (target macos baru assembly subset terakit Mach-O).
# Formula ini struktur siap-pakai: perbarui url+sha256 ke
# tarball rilis macOS resmi begitu binary macOS tersedia,
# lalu ajukan tap sendiri (dugongyete-ui/homebrew-dzeck)
# sebelum homebrew-core.
class Dzeck < Formula
  desc "Bahasa pemrograman DZECK (self-hosting)"
  homepage "https://dugongyete-ui.github.io/dzeck/"
  url "https://github.com/dugongyete-ui/dzeck/releases/download/v2.0.0/dzeck-2.0.0-macos.tar.gz"
  version "2.0.0"
  # sha256 diisi dari dist/SHA256SUMS rilis yang sama:
  sha256 "0000000000000000000000000000000000000000000000000000000000000000"
  license "MIT"

  def install
    odie "Binary native macOS DZECK belum tersedia; lihat packaging/macos/README-MACOS.md" unless File.exist?("bin/dzeckc-dzeck")
    bin.install Dir["bin/*"]
    (share/"dzeck").install Dir["share/dzeck/*"]
  end

  test do
    assert_match "Hello from DZECK", shell_output("#{bin}/dzeckc-dzeck --version")
  end
end
