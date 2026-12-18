class Gargammel < Formula
  desc "Simulate ancient DNA fragments, damage and contamination"
  homepage "https://github.com/grenaud/gargammel"
  url "https://github.com/grenaud/gargammel/archive/refs/tags/1.3.1.tar.gz"
  sha256 "6111da08efa2e490a5b9c6cf7a5a2cb57474488830438f1fc00ba5925aaf0ead"
  license "GPL-3.0-only"

  depends_on "cmake" => :build
  depends_on "python"
  depends_on "samtools"
  uses_from_macos "perl"
  uses_from_macos "zlib"

  # libgab at the commit the Bioconda and Ubuntu packages use (EOF fix on aarch64)
  resource "libgab" do
    url "https://github.com/grenaud/libgab/archive/7342b985a8b731c4ae9fc6c2a38de5e865498768.tar.gz"
    sha256 "c404578183fcb9ff02b550f45dcabda073f93925b4164cb2825f7717abdcb316"

    # honor CXX and AR, add <stddef.h>; the paths in the patch start at libgab/
    patch :p2 do
      url "https://raw.githubusercontent.com/grenaud/homebrew-tap/46395ca7e51371a97e5eea959ad5f3f3fbb93b2b/patches/gargammel/libgab-makefiles.patch"
      sha256 "604cdf408ebf60bae5b3d61a6e53bd16c480c4b3f0d36945227f1e3a47ac85af"
    end
  end

  # linked statically, as in the Bioconda package (Homebrew's own bamtools is a shared library)
  resource "bamtools" do
    url "https://github.com/pezmaster31/bamtools/archive/refs/tags/v2.5.3.tar.gz"
    sha256 "7d4e59bac7c03bde488fe43e533692f78b5325a097328785ec31373ffac08344"
  end

  def install
    bt = buildpath/"bt"
    resource("bamtools").stage do
      system "cmake", "-S", ".", "-B", "build", "-DBUILD_SHARED_LIBS=OFF",
             *std_cmake_args(install_prefix: bt)
      system "cmake", "--build", "build"
      system "cmake", "--install", "build"
    end

    resource("libgab").stage buildpath/"libgab"
    # gzstream/ is on the include path: its "version" file would shadow the C++ <version> header
    mv "libgab/gzstream/version", "libgab/gzstream/version.txt"

    # std::ptr_fun was removed in C++17, which Apple's clang uses by default
    inreplace "libgab/libgab.h" do |f|
      f.gsub! "not1(ptr_fun<int, int>(isspace))", "[](int c) { return !isspace(c); }"
      f.gsub! "not1(std::ptr_fun<int, int>(isspace))", "[](int c) { return !isspace(c); }"
    end

    # the layout the Makefiles expect: bamtools/src and bamtools/build/src/libbamtools.a
    mkdir_p "bamtools/build/src"
    ln_s bt/"include/bamtools", "bamtools/src"
    ln_s bt/"lib/libbamtools.a", "bamtools/build/src/libbamtools.a"

    # no -j: the libgab Makefiles are not safe for parallel make
    system "make", "-C", "libgab", "CXX=#{ENV.cxx}",
           "BAMTOOLSINC=#{bt}/include/bamtools", "BAMTOOLSLIB=#{bt}/lib"
    binaries = %w[fragSim deamSim adptSim fasta2fastas damage_patterns2prof
                  mapDamage2prof seqProf seqSim]
    system "make", "-C", "src", "CXX=#{ENV.cxx}", *binaries

    # the upstream layout is kept in libexec/gargammel: gargammel.pl runs src/<program> next to
    # itself, and deamSim finds its built-in matrices in matrices/ next to its own binary
    libexec_src = libexec/"gargammel/src"
    (libexec_src/"matrices").mkpath
    binaries.each do |b|
      libexec_src.install "src/#{b}"
      bin.install_symlink libexec_src/b
    end
    (libexec_src/"matrices").install Dir["src/matrices/*.dat"]
    libexec_src.install "src/makeTrustedBed.py"
    bin.install_symlink libexec_src/"makeTrustedBed.py"

    inreplace "gargammel.pl", /^#!.*perl.*$/, "#!/usr/bin/env perl"
    (libexec/"gargammel").install "gargammel.pl"
    bin.install_symlink libexec/"gargammel/gargammel.pl" => "gargammel"
    bin.install_symlink libexec/"gargammel/gargammel.pl"
    doc.install "README.md", "RELEASE_NOTES.md"
  end

  test do
    assert_match "gargammel", shell_output("#{bin}/gargammel --help 2>&1")
    assert_match "fragSim", shell_output("#{bin}/fragSim 2>&1", 1)
    assert_match "deamSim", shell_output("#{bin}/deamSim 2>&1", 1)
    assert_match "seqSim", shell_output("#{bin}/seqSim -h 2>&1")
    assert_match "makeTrustedBed", shell_output("#{bin}/makeTrustedBed.py --help")
    assert_path_exists libexec/"gargammel/src/matrices/single-5.dat"

    # a tiny end-to-end run: one 2 kb endogenous genome, 200 fragments, reads written by seqSim
    %w[endo bact cont].each { |d| (testpath/"in"/d).mkpath }
    rng = Random.new(1)
    seq = Array.new(2000) { "ACGT"[rng.rand(4)] }.join.scan(/.{1,60}/).join("\n")
    (testpath/"in/endo/g.fa").write ">g\n#{seq}\n"
    system formula_opt_bin("samtools")/"samtools", "faidx", "in/endo/g.fa"
    system bin/"gargammel", "--comp", "0,0,1", "-n", "200", "-l", "35", "--seed", "7",
           "-o", "out", "in"
    assert_path_exists "out_s1.fq.gz"
    assert_path_exists "out_s2.fq.gz"
  end
end
