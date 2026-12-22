class Insertsize < Formula
  desc "Fragment-length (insert size) distributions from BAM, SAM and CRAM files"
  homepage "https://github.com/grenaud/insertsize"
  url "https://github.com/grenaud/insertsize/archive/refs/tags/v1.0.2.tar.gz"
  sha256 "6a854f90035adceae6de378ed88cbfc455fe9a6a485acd8367633485e019d32d"
  license "GPL-3.0-or-later"

  depends_on "htslib"
  depends_on "samtools" => :test
  uses_from_macos "zlib"

  # libgab (GPL-3.0) and its gzstream (LGPL-2.1), compiled into the binary as the Ubuntu package does
  resource "libgab" do
    url "https://github.com/grenaud/libgab/archive/76731b7a2562d55ed59241a1f0a640bf88e593cc.tar.gz"
    sha256 "d0261ed35b435c372030095cf3492eb673a1c0a774f4d8372cedf9591cf7163b"
  end

  def install
    resource("libgab").stage buildpath/"lib/libgab"
    # gzstream/ is on the include path: its "version" file would shadow the C++ <version> header
    mv "lib/libgab/gzstream/version", "lib/libgab/gzstream/version.txt"

    cxx = [ENV.cxx, "-std=c++11", "-O2", "-I#{Formula["htslib"].opt_include}"]
    cd "lib/libgab" do
      %w[libgab FastQObj FastQParser PutProgramInHeaderHTS].each do |f|
        system(*cxx, "-I.", "-Igzstream", "-c", "#{f}.cpp", "-o", "#{f}.o")
      end
      system(*cxx, "-I.", "-Igzstream", "-c", "gzstream/gzstream.C", "-o", "gzstream/gzstream.o")
      system "ar", "rcs", "libgab-brew.a", "libgab.o", "FastQObj.o", "FastQParser.o",
             "PutProgramInHeaderHTS.o", "gzstream/gzstream.o"
    end
    cd "src" do
      system(*cxx, "-I../lib/libgab", "-I../lib/libgab/gzstream", "-c", "insize.cpp", "-o", "insize.o")
      system ENV.cxx, "-o", "insize", "insize.o", "../lib/libgab/libgab-brew.a",
             "-L#{Formula["htslib"].opt_lib}", "-lhts", "-lz", "-lpthread", "-lm"
    end

    bin.install "src/insize"
    pkgshare.install "test"
    doc.install "README.md"
  end

  test do
    assert_match "BAM file", shell_output("#{bin}/insize 2>&1 || true")
    # the upstream regression tests: ten checks of insize's output on test.sam, converted to BAM
    cp_r pkgshare/"test", testpath
    ENV["INSIZE"] = bin/"insize"
    ENV["SAMTOOLS"] = Formula["samtools"].opt_bin/"samtools"
    system "bash", "test/run_tests.sh"
  end
end
