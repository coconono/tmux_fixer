class TmuxLocalnet < Formula
  desc "Terminal multiplexer with embedded Info.plist for macOS Local Network privacy"
  homepage "https://tmux.github.io/"
  url "https://github.com/tmux/tmux/releases/download/3.8a/tmux-3.8a.tar.gz"
  sha256 "fabf29af2d69e2760f3d07aed912f281907290a25ec4459e31e4b8cff154d0c9"
  license "ISC"

  depends_on "pkgconf" => :build
  depends_on "jemalloc"
  depends_on "libevent"
  depends_on "ncurses"
  depends_on "utf8proc"

  uses_from_macos "bison" => :build

  conflicts_with "tmux", because: "both install a tmux binary"

  def install
    (buildpath/"Info.plist").write <<~EOS
      <?xml version="1.0" encoding="UTF-8"?>
      <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
      <plist version="1.0">
      <dict>
        <key>CFBundleIdentifier</key>
        <string>com.github.tmux</string>
        <key>CFBundleName</key>
        <string>tmux</string>
        <key>CFBundleVersion</key>
        <string>#{version}</string>
        <key>NSLocalNetworkUsageDescription</key>
        <string>tmux and programs run inside it need access to devices on your local network.</string>
      </dict>
      </plist>
    EOS
    ENV.append "LDFLAGS", "-Wl,-sectcreate,__TEXT,__info_plist,#{buildpath}/Info.plist"

    args = %W[
      --enable-sixel
      --sysconfdir=#{etc}
      --enable-utf8proc
    ]

    system "./configure", *args, *std_configure_args
    system "make", "install"

    pkgshare.install "example_tmux.conf"

    # Re-sign ad hoc so the embedded Info.plist is bound to the signature.
    system "codesign", "--force", "-s", "-", "--identifier", "com.github.tmux", bin/"tmux"
  end

  def caveats
    <<~EOS
      Built with an embedded Info.plist so macOS can prompt for Local Network access.
      Restart the tmux server (tmux kill-server) after installing.
    EOS
  end

  test do
    system bin/"tmux", "-V"
    assert_match "__info_plist", shell_output("otool -l #{bin}/tmux")
    assert_match "Info.plist entries=4", shell_output("codesign -dvvv #{bin}/tmux 2>&1")
  end
end
