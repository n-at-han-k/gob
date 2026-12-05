class Gob < Formula
  desc "A Ruby-to-Go transpiler"
  homepage "https://github.com/n-at-han-k/gob"
  version "2.0.0"
  license "Apache-2.0"
  depends_on :linux

  on_linux do
    if Hardware::CPU.arm?
      url "https://github.com/n-at-han-k/gob/releases/download/v#{version}/gob_linux_arm64"
      sha256 "SKIP"
    else
      url "https://github.com/n-at-han-k/gob/releases/download/v#{version}/gob_linux_amd64"
      sha256 "SKIP"
    end
  end

  def install
    binary = stable.url.split("/").last
    bin.install binary => "gob"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/gob version")
  end
end
