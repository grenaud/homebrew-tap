class Pandia < Formula
  desc "Rotate and orient circular genomes before multiple sequence alignment"
  homepage "https://github.com/grenaud/pandia"
  url "https://github.com/grenaud/pandia/archive/refs/tags/v2.0.0.tar.gz"
  sha256 "876502dfea99011985a299d70c83969bcd12f5604f6b44c8d36c6253127718d3"
  license "MIT"

  depends_on "cmake" => :build
  uses_from_macos "zlib"

  def install
    system "cmake", "-S", ".", "-B", "build", *std_cmake_args
    system "cmake", "--build", "build"
    # the upstream tests: unit tests and the quick-start run checked against its truth table
    system "ctest", "--test-dir", "build", "--output-on-failure"
    system "cmake", "--install", "build"
    pkgshare.install "examples"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/pandia --version")

    # six great-ape mitogenomes with random starts, three of them reverse-complemented
    output = shell_output("#{bin}/pandia -i #{pkgshare}/examples/apes6.fasta -o out/apes6 -t 2 2>&1")
    assert_match "6 sequences, 3 reverse-complemented, 0 unplaced", output
    assert_equal 6, (testpath/"out/apes6.fasta").read.scan(/^>/).size
    assert_equal 6, (testpath/"out/apes6.gfa").read.scan(/^P\t/).size
  end
end
