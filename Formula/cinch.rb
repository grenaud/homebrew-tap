class Cinch < Formula
  include Language::Python::Virtualenv

  desc "Predict the ctDNA fraction of cell-free DNA from fragment lengths"
  homepage "https://github.com/grenaud/cinch"
  url "https://github.com/grenaud/cinch/archive/refs/tags/v1.0.0.tar.gz"
  sha256 "03b84d507bb05b013d816c61b7932176b8dce0e3d06db028c7a3fd2cf18b744b"
  license "MIT"

  depends_on "insertsize"
  depends_on "numpy"
  depends_on "python@3.14"
  depends_on "samtools"
  depends_on "scipy"

  resource "cloudpickle" do
    url "https://files.pythonhosted.org/packages/59/df/0bf7ef6c2534c140bb4c3d787e1557542e50a96b393659efaa4f39f9a45a/cloudpickle-3.1.3.tar.gz"
    sha256 "cbe9fde14429a5db009ea05ce94e5182cf998c97b96918d50c10f73f9c2f4f33"
  end

  resource "joblib" do
    url "https://files.pythonhosted.org/packages/d5/1d/537ab090f302b838943a1b56497dd53059b9a9b46a074936470173a2e207/joblib-1.6.0.tar.gz"
    sha256 "2ccc96785b12046c08fd6d55839c12857831b54a3c1673ffadd2f04bfc4eda03"
  end

  resource "narwhals" do
    url "https://files.pythonhosted.org/packages/bd/9c/99e9985bc677f8ec846638c3ba2bc359ffa26f73bf5e598168b5dcfcd39d/narwhals-2.31.0.tar.gz"
    sha256 "f41ade477d3e252841b2dc89b6085933f598560859fc32413f8b0dab636a8aec"
  end

  resource "scikit-learn" do
    url "https://files.pythonhosted.org/packages/6a/da/b51443e5b14fa8958d7b48adf27efd7f81b6086a30531ba38b04d03d36ef/scikit_learn-1.10.0.tar.gz"
    sha256 "e69db5781da26e02a7b626538ca35738036431239ca29b45ce7c37a9bdc2c219"
  end

  resource "threadpoolctl" do
    url "https://files.pythonhosted.org/packages/56/97/b4748951a683e369513691c8eea33d100298d556308dcb0ab66b132a67f0/threadpoolctl-3.8.0.tar.gz"
    sha256 "01080674ad7ac6182429c918a79de92da789bb448acc02fc0b620b1abd6b6137"
  end

  def install
    venv = virtualenv_create(libexec, "python3")
    # numpy and scipy are Homebrew's; make them visible in the virtual environment
    site_packages = Language::Python.site_packages("python3")
    %w[numpy scipy].each do |name|
      (libexec/site_packages/"homebrew-#{name}.pth").write formula_opt_libexec(name)/site_packages
    end
    # scikit-learn has no Homebrew formula. It and its pure-Python dependencies are built from
    # their sdists with pip's build isolation, which fetches the build tools (Cython, meson-python)
    resources.each do |r|
      r.stage do
        system libexec/"bin/python", "-m", "pip", "install", "--no-deps", "--ignore-installed",
               "--no-binary", ":none:", "--verbose", "."
      end
    end
    venv.pip_install_and_link buildpath
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/cinch --version")
    system bin/"cinch", "train", "--help"
    system bin/"cinch", "predict", "--help"
    # insize (insertsize) reads the alignments; check that cinch finds it and the libraries import
    system libexec/"bin/python", "-c", "import sklearn.decomposition, scipy, numpy, cinch.model"
    assert_match "BAM file", shell_output("#{formula_opt_bin("insertsize")}/insize 2>&1 || true")
  end
end
