class Rohan < Formula
  desc "Joint estimates of heterozygosity and runs of homozygosity"
  homepage "https://grenaud.github.io/ROHan/"
  url "https://github.com/grenaud/ROHan/archive/refs/tags/v1.1.0.tar.gz"
  sha256 "277a0892823f4a4bc0a2756850eac9f165320e709081a31224fbe26c3824084c"
  license "GPL-3.0-only"

  # only the test: it sorts and indexes a small simulated BAM file
  depends_on "samtools" => :test
  depends_on "gsl"
  depends_on "htslib"
  depends_on "libharu"

  uses_from_macos "zlib"

  # rohan compiles against samtools' bedidx.c and headers (libst.a), which the
  # samtools formula does not install. Keep this at the version of htslib.
  resource "samtools" do
    url "https://github.com/samtools/samtools/releases/download/1.25/samtools-1.25.tar.bz2"
    sha256 "8bbd2b3cb447953149a74ab0b00e3ec4e88a789a27b8373a31fa6b5b2dee02b1"
  end

  # libgab has no formula; ROHan's Makefile clones its master branch.
  resource "libgab" do
    url "https://github.com/grenaud/libgab/archive/7342b985a8b731c4ae9fc6c2a38de5e865498768.tar.gz"
    sha256 "c404578183fcb9ff02b550f45dcabda073f93925b4164cb2825f7717abdcb316"
  end

  def install
    # The repository ships a prebuilt static Linux binary: build from source instead.
    rm "bin/rohan"

    # HPDF_Page_SetDash() takes an HPDF_REAL dash pattern since libharu 2.4.0
    inreplace "src/PdfWriter.h", "const HPDF_UINT16 DASH_MODE1[] = {3};",
                                 "const HPDF_REAL DASH_MODE1[] = {3};"

    htslib = Formula["htslib"]

    # samtools' libst.a (bedidx.o, bam.o, sam_opts.o, sam_utils.o), against the htslib formula
    (buildpath/"lib/samtools").install resource("samtools")
    cd "lib/samtools" do
      system "./configure", "--with-htslib=#{htslib.opt_prefix}", "--without-curses"
      system "make", "libst.a"
    end

    # libgab.a and gzstream's libgzstream.a
    (buildpath/"lib/libgab").install resource("libgab")
    # gzstream/ is on the include path: its "version" file would shadow libc++'s <version>
    mv "lib/libgab/gzstream/version", "lib/libgab/gzstream/version.txt"
    cd "lib/libgab" do
      system "make", "CXX=#{ENV.cxx} -std=c++11", "libgab.a"
      system "make", "-C", "gzstream", "CXX=#{ENV.cxx} -std=c++11", "libgzstream.a"
      system "ranlib", "libgab.a", "gzstream/libgzstream.a"
    end

    # The objects of src/Makefile's ../bin/rohan target, through its pattern rule;
    # the link is done here, against the shared htslib, libharu and GSL.
    objs = %w[rohan.o PdfWriter.o Hmm.o HmmState.o HmmLikelihood.o RohMuEstimator.o HetRateMLE.o
              DataChunk.o DataToWrite.o GenoResults.o PositionResult.o miscfunc.o
              GenomicWindows.o GenomicRange.o]
    cxxflags = %W[
      -Wall -O3
      -I../lib/libgab -I../lib/libgab/gzstream -I../lib/samtools
      -I#{htslib.opt_include} -I#{formula_opt_include("libharu")} -I#{formula_opt_include("gsl")}
      -c
    ]
    cd "src" do
      system "make", "CXX=#{ENV.cxx} -std=c++11", "CXXFLAGS=#{cxxflags.join(" ")}", *objs
      system ENV.cxx, "-o", "rohan", *objs,
             "../lib/libgab/libgab.a", "../lib/libgab/gzstream/libgzstream.a", "../lib/samtools/libst.a",
             "-L#{htslib.opt_lib}", "-L#{formula_opt_lib("libharu")}", "-L#{formula_opt_lib("gsl")}",
             "-lhpdf", "-lhts", "-lgsl", "-lgslcblas", "-lz", "-lpthread"
    end

    # rohan finds its default profiles and pre-computed coverage tables
    # (preComputated/coverageprior/*.bin) in ../ from the directory of its resolved
    # location, so keep the repository layout in share/rohan, as the Bioconda package does.
    (pkgshare/"bin").install "src/rohan"
    pkgshare.install "deaminationProfile", "illuminaProf", "DNAprof", "preComputated"

    # A wrapper rather than a symlink: rohan locates itself from argv[0], and a bare
    # "rohan" found on the PATH is first resolved against the working directory.
    bin.write_exec_script pkgshare/"bin/rohan"
  end

  test do
    # --help exits with status 1. It prints the default profiles, which rohan resolves
    # relative to its own location and which must exist for that to succeed.
    output = shell_output("#{bin}/rohan --help 2>&1", 1)
    assert_match "rohan [options] [fasta file] [bam file]", output
    assert_match "co-estimates heterozygosity", output
    assert_match "share/rohan/deaminationProfile/none.prof", output
    assert_path_exists pkgshare/"preComputated/coverageprior/correctionCov_8.bin"

    # A short run on a small simulated diploid chromosome (200 kb, one heterozygous site
    # per kb, about 6X), which also reads the pre-computed coverage priors. The simulated
    # heterozygosity is 0.001.
    rng = Random.new(7)
    len = 200_000
    ref = Array.new(len) { "ACGT"[rng.rand(4)] }
    alt = ref.dup
    (499...len).step(1000) do |i|
      alt[i] = ("ACGT".chars - [ref[i]]).sample(random: rng)
    end
    ref = ref.join
    alt = alt.join
    wrapped = ref.scan(/.{1,60}/).join("\n")
    (testpath/"ref.fa").write(">chrT\n#{wrapped}\n")
    sam = ["@HD\tVN:1.6\tSO:unsorted", "@SQ\tSN:chrT\tLN:#{len}", "@RG\tID:rg1\tSM:tiny"]
    12_000.times do |n|
      start = rng.rand(len - 100)
      source = if rng.rand < 0.5
        ref
      else
        alt
      end
      seq = source[start, 100]
      read_id = n + 1
      sam << ["r#{read_id}", 0, "chrT", start + 1, 60, "100M", "*", 0, 0, seq, "I" * 100, "RG:Z:rg1"].join("\t")
    end
    (testpath/"reads.sam").write("#{sam.join("\n")}\n")
    samtools = formula_opt_bin("samtools")/"samtools"
    system samtools, "sort", "-o", "reads.bam", "reads.sam"
    system samtools, "index", "reads.bam"
    system samtools, "faidx", "ref.fa"
    (testpath/"autosomes.txt").write("chrT\n")
    system bin/"rohan", "--size", "100000", "--chains", "1000", "--seed", "42",
           "--auto", "autosomes.txt", "-t", "2", "-o", "tiny", "ref.fa", "reads.bam"
    summary = (testpath/"tiny.summary.txt").read
    theta = summary[/^Genome-wide theta outside ROH:\t([0-9.e-]+)/, 1].to_f
    assert_operator theta, :>, 0.0005
    assert_operator theta, :<, 0.002
    assert_path_exists "tiny.hEst.gz"
  end
end
