# JupyDo builder: final large-scale test (December 2026)

Every image of two fixed lists was turned into a JupyDo environment by the JupyDo builder
and tested, natively and in emulation, on both architectures. This folder holds the
results, the build log of every image, a description of every machine, and an extra
check on 10 random images.

## Summary

| List | Machine | Images | PASS | REFUSED | UNAVAILABLE | FAIL |
|---|---|---|---|---|---|---|
| amd64 | amd64 (native) | 1335 | 1302 | 32 | 1 | 0 |
| amd64 | arm64 (emulated, QEMU) | 1335 | 1302 | 32 | 1 | 0 |
| arm64 | arm64 (native) | 48 | 38 | 10 | 0 | 0 |
| arm64 | amd64 (emulated, QEMU) | 48 | 38 | 10 | 0 | 0 |

Native and emulated runs give the same result. No image had packages removed by the
build (`removed` column). With all optional modules (Apptainer, desktop, IGV, RStudio,
VS Code) built together, every image that passed passes with its modules too, apart from:

- module warnings (a module left out on purpose, or the image's own software): the
  RStudio and Apptainer of `mpgagebioinformatics/posit:nightly` (Posit Workbench, which
  needs a license, and an Apptainer set up for its authors' cluster), and the desktop of
  `bioinformaticsmusc/shinycellplus` (adding it would remove libraries of the image);
- 17 images (Ubuntu 16.04/18.04) for which no module exists: their row says `-`.

REFUSED = images JupyDo does not support: Debian 10/11, images too old for JupyDo's Python
(glibc 2.19), images not based on Debian/Ubuntu. UNAVAILABLE = deleted from its registry
(`quay.io/biocontainers/mhcflurry`). The reason of each is in the `reason` column.

## What was run

- Builder: commit `edd2bf70bb90ce31c8765c24f9a3e0893b58405f` of
  https://github.com/ReproducibleBioinformatics/Jupydo_Builder, test script `scripts/test-all.sh big`, split over the machines by
  `scripts/bigtest/run-final.sh` (roles `amd64`, `arm64-a`, `arm64-b`). The builder source
  of this Zenodo version is commit `28d9bcc`: the same builder and tests, plus this
  description, the build-cache setting of the arm64-a role written in `run-final.sh`
  (used in the run, set by hand at its start) and the image verification tool.
- Bundles: the vendored bundles of this Zenodo record (the machines used version 3,
  record 24365831, whose bundle files are identical to this version's; only the builder
  source changed).
- Lists: `lists/bigtest/bigtest-2026-10-27-amd64.tsv` (1335 images) and
  `bigtest-2026-10-27-arm64.tsv` (48), images pinned by digest; the amd64 list split in
  4 parts for the native run (`amd64-part0..3.tsv`) and 9 for the emulated one
  (`amd64-emu-part0..8.tsv`).
- Emulation: QEMU 10.2.3 (static, from `tonistiigi/binfmt@sha256:400a4873...`, the same
  one `scripts/setup-host.sh` installs) on every machine, with the flags POCF.
- Machines (details in each part's `environment.txt`):
  - amd64: AMD EPYC 9454P, 96 threads, 377 GB, Ubuntu 24.04.4, Docker 29.4.3 (a shared
    server: Docker's build cache kept up to 500 GB);
  - arm64 (two identical machines): NVIDIA GB10 (Cortex-X925/A725), 20 threads, 122 GB,
    Ubuntu 24.04.5, Docker 29.6.2 (on the machine shared with other work, role arm64-a,
    the build cache was kept up to 20 GB; it changes only speed).
- Time: started 3 December 2026 at 09:45 (CET), last part finished 5 December at 16:48
  (about 55 hours; the emulated amd64 list was the longest part).

## Files

- `combined/summary.tsv`: the table above, per list and machine.
- `combined/<list>-on-<machine>.tsv`: one row per image (all parts together).
- `results/bigtest-<list>-on-<machine>[-partN|-emu-partN]/`: each part as it was run:
  `big-results.tsv`, `environment.txt` (machine, builder commit, Docker, QEMU) and
  `logs/` (the build and test log of every image: `<image>-<arch>.log` the environment
  without modules, `<image>-<arch>-all.log` with all modules).
- `image-verification/` (tool: `scripts/bigtest/verify-images.sh`): an extra check on 10 images picked at random (fixed seed) among
  those that passed with all modules, 5 native and 5 emulated: for each one, an inventory
  of what the ORIGINAL image contains (the Python modules of each of its Pythons, its R
  packages, its own programs), a random sample of it plus everything named like the
  image's tool, tried in the original image and in the JupyDo environment as the user
  JupyDo starts. Result: 464 of the 464 items that work in the original images work in
  the JupyDo environments (`verify-results/*/report.txt`; the tool: `verify-tool/`).

## Run it again

On the machines (see the builder's README for the details):

```bash
git clone https://github.com/ReproducibleBioinformatics/Jupydo_Builder.git && cd Jupydo_Builder
git checkout edd2bf70bb90ce31c8765c24f9a3e0893b58405f
sudo scripts/setup-host.sh
scripts/get-vendor.sh
scripts/bigtest/run-final.sh amd64      # on the amd64 machine; arm64-a and arm64-b on the arm64 ones
```

Images deleted from their registries since December 2026 will be UNAVAILABLE; all the
others are the same images (pinned by digest).
