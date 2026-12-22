# Homebrew tap for grenaud's tools

Formulae for ancient-DNA and population-genetics software from
[github.com/grenaud](https://github.com/grenaud), for macOS and Linux.

```
brew tap grenaud/tap
brew install gargammel
```

or in one step: `brew install grenaud/tap/gargammel`.

| Formula | What it does | Source |
|---|---|---|
| `gargammel` | simulates ancient DNA fragments, damage and contamination | [grenaud/gargammel](https://github.com/grenaud/gargammel) |
| `rohan` | runs of homozygosity and heterozygosity from low-coverage genomes | [grenaud/ROHan](https://github.com/grenaud/ROHan) |
| `leehom` | Bayesian reconstruction and adapter trimming of ancient DNA reads | [grenaud/leeHom](https://github.com/grenaud/leeHom) |
| `insertsize` | fragment-length (insert size) distributions from BAM, SAM and CRAM files | [grenaud/insertsize](https://github.com/grenaud/insertsize) |
| `cinch` | predicts the ctDNA fraction of cell-free DNA from fragment lengths (needs `insertsize`) | [grenaud/cinch](https://github.com/grenaud/cinch) |
| `pandia` | rotates and reverse-complements circular genomes (mitogenomes, plasmids) before alignment | [grenaud/pandia](https://github.com/grenaud/pandia) |

The formulae build from the tagged release tarballs. Every change is built and tested on Apple Silicon macOS and on Linux
by GitHub Actions. Intel Macs are not covered by the tests (the GitHub Intel runner hangs in Homebrew's tap check).

The same tools are also on [Bioconda](https://bioconda.github.io) and, for Ubuntu, in
[Launchpad PPAs](https://launchpad.net/~grenaud). See the README of each tool for how to cite it.

## Reporting problems

Open an issue here for a formula that does not build or install. Problems with the programs themselves belong in the
issue tracker of the tool.
