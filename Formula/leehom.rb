class Leehom < Formula
  desc "Bayesian adapter trimming and merging of paired-end reads (ancient DNA)"
  homepage "https://grenaud.github.io/leeHom/"
  url "https://github.com/grenaud/leeHom/archive/refs/tags/1.3.1.tar.gz"
  sha256 "f9b7fb24080af9c8f236685f67be72ac725a61edafdce8b061266f800914d133"
  license "GPL-3.0-or-later"

  depends_on "htslib"
  uses_from_macos "zlib"

  # GitHub tarballs do not contain the git submodules: libgab at the submodule commit of the
  # 1.3.1 tag (same as the Bioconda recipe). The htslib submodule is replaced by Homebrew's htslib.
  resource "libgab" do
    url "https://github.com/grenaud/libgab/archive/4a917baa1677a1aa21974a0e139a3e6fa901d222.tar.gz"
    sha256 "4b9fe0ca16090085c958dc74fc2a4a9781cd895e0b811383ec7808ff3811fb04"
  end

  def install
    resource("libgab").stage buildpath/"libgab"
    # gzstream/ is on the include path: its "version" file would shadow the C++ <version> header
    mv "libgab/gzstream/version", "libgab/gzstream/version.txt"
    # std::ptr_fun was removed in C++17, and libc++ (Apple clang's default C++17 mode) leaves it out
    inreplace "libgab/libgab.h", /not1\((?:std::)?ptr_fun<int, int>\(isspace\)\)/,
              "[](int c) { return !isspace(c); }"

    # only the parts of libgab that leeHom uses (as in the Ubuntu package): libgab's own
    # Makefile also builds test programs and looks for bamtools and samtools
    htslib = Formula["htslib"]
    cd "libgab" do
      system ENV.cxx, "-O2", "-I.", "-Igzstream", "-I#{htslib.opt_include}", "-c",
             "libgab.cpp", "PutProgramInHeaderHTS.cpp", "FastQObj.cpp", "FastQParser.cpp"
      system "ar", "cr", "libgab.a", "libgab.o", "PutProgramInHeaderHTS.o", "FastQObj.o", "FastQParser.o"
      system "ranlib", "libgab.a"
      cd "gzstream" do
        system ENV.cxx, "-O2", "-I.", "-c", "gzstream.C"
        system "ar", "cr", "libgzstream.a", "gzstream.o"
        system "ranlib", "libgzstream.a"
      end
    end

    # the version normally comes from git, which a tarball does not have
    (buildpath/"src/version.h").write "#define VERSION \"#{version}\"\n"

    # HTSLIBINC/HTSLIBLIB: use Homebrew's htslib instead of building the submodule.
    # The AVX2 kernels are only compiled on x86_64 and chosen at run time; arm64 uses the
    # portable code, which gives the same results.
    system "make", "-C", "src", "CXX=#{ENV.cxx}",
           "HTSLIBINC=#{htslib.opt_include}", "HTSLIBLIB=#{htslib.opt_lib}",
           "LIBGABINC=#{buildpath}/libgab", "LIBGABLIB=#{buildpath}/libgab", "leeHom"

    bin.install "src/leeHom"
    pkgshare.install "src/approxDist.R"
    doc.install "README.md"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/leeHom --version")
    # the usage message exits with status 1
    assert_match "--ancientdna", shell_output("#{bin}/leeHom --help 2>&1", 1)

    # one pair of reads from a 40 bp fragment followed by the default Illumina adapters
    insert = "ACGTTGCAAGCTTCGATCGGATCCATGCATGGCCTTAAGC"
    rc = insert.reverse.tr("ACGT", "TGCA")
    r1 = "#{insert}AGATCGGAAGAGCACACGTCTGAACTCCAGTCACCGATTCGATCTCGTATG"[0, 76]
    r2 = "#{rc}AGATCGGAAGAGCGTCGTGTAGGGAAAGAGTGTAGATCTCGGTGGTCGCCGTATCATT"[0, 76]
    (testpath/"r1.fq").write "@read1/1\n#{r1}\n+\n#{"I" * 76}\n"
    (testpath/"r2.fq").write "@read1/2\n#{r2}\n+\n#{"I" * 76}\n"
    system bin/"leeHom", "-fq1", "r1.fq", "-fq2", "r2.fq", "-fqo", "out"
    assert_match insert, shell_output("gunzip -c out.fq.gz")
  end
end
