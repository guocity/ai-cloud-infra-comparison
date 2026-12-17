# syntax=docker/dockerfile:1.7
#
# Standalone Dockerfile recreating the public toolchain of this Muse computer.
# It does not copy the Muse runtime, credentials, cookies, browser profile,
# connectors, memory, or internal helper scripts. The managed Chromium
# browser Muse uses is a separate service and is not included here.
#
# OBSERVED MACHINE (inspected Thursday, Dec 17, 2026)
#   Ubuntu 24.04.5 LTS, Linux 7.0.0-57-generic, x86_64
#   AMD EPYC 9D25, 4 visible vCPUs, 7.8 GiB visible RAM, 1.0 GiB swap
#   Home filesystem btrfs 150 GB; overlay root 7.5 GB; tmpfs /tmp 512 MB
#   No GPU device exposed, no desktop, no DISPLAY in the shell
#   User: root (UID/GID 0), HOME=/home/hatch, workspace ~/workspace
#   Node 24.22.1, npm 10.9.4, Bun 1.4.4 (no pnpm)
#   Python 3.12.3 (Ubuntu), pip 24.0 (no uv, no Go, no Rust/Cargo)
#   gcc/g++ 13.3.0, GNU Make 4.3, Git 2.43.0, GitHub CLI 2.102.0
#   LibreOffice 24.2.7.2, FFmpeg 8.1.2, poppler-utils 24.02.0
#   ripgrep 14.1.0, jq 1.7, sqlite3 3.45.1, tmux 3.4, zip, rsync 3.2.7
#   No local Chrome/Chromium binary and no Playwright in the shell
#
# NOT PRESENT ON THE MACHINE
#   Docker, pnpm, uv, Go, Rust/Cargo, PostgreSQL client, Tesseract, Pandoc,
#   ImageMagick, qpdf, Ghostscript, Java, TeX
#
# BUILD AND RUN
#   docker build -f Dockerfile -t muse-computer .
#   mkdir -p workspace
#   docker run --rm -it -v "$PWD/workspace:/home/hatch/workspace" muse-computer
#
#   Docker uses the host kernel, not 7.0.0-57-generic, and Docker's own CPU,
#   memory, and disk limits, not the vCPU/RAM/disk sizes above.
#   On Apple Silicon, add --platform linux/amd64 to both build and run.
#
# OPTIONAL BUILD SWITCH
#   --build-arg INSTALL_OFFICE=0   skip LibreOffice
#
# QUICK CHECK
#   docker run --rm muse-computer muse-inventory
#
# NOTE ON VERSIONS
#   Ubuntu package versions move with the 24.04 archive, and a couple of
#   observed packages are custom builds (ffmpeg, poppler-utils), so a fresh
#   build lands close to, not always exactly on, the versions above.

FROM ubuntu:24.04

ARG INSTALL_OFFICE=1
ARG BUN_VERSION=1.4.4
ARG GH_VERSION=2.102.0
ARG NPM_VERSION=10.9.4

LABEL org.opencontainers.image.title="Muse computer toolchain" \
      org.opencontainers.image.description="Ubuntu 24.04 recreation of the public tools on a Muse computer"

USER root
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ENV LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    TZ=Etc/UTC \
    DEBIAN_FRONTEND=noninteractive \
    HOME=/home/hatch

# Core CLI, compilers, documents, and fonts. Unlike the Grok Bot machine,
# this one has g++, make, zip, rsync, and sqlite3.
RUN <<'APT'
set -euo pipefail
case "$INSTALL_OFFICE" in 0|1) ;; *) echo 'INSTALL_OFFICE must be 0 or 1' >&2; exit 2 ;; esac

core=(
    bash binutils ca-certificates curl file gcc g++ make git gnupg iproute2 jq
    openssh-client openssl patch procps psmisc ripgrep rsync sqlite3 sudo tmux
    tzdata unzip wget xz-utils zip
    python3 python3-venv python3-pip
    ffmpeg poppler-utils
    fontconfig fonts-dejavu-core fonts-dejavu-mono fonts-liberation
    fonts-noto-cjk fonts-noto-color-emoji
)

office=(libreoffice-writer libreoffice-calc libreoffice-impress libreoffice-draw)

all=("${core[@]}")
if [[ $INSTALL_OFFICE == 1 ]]; then all+=("${office[@]}"); fi

apt-get update
apt-get install -y --no-install-recommends "${all[@]}"
rm -rf /var/lib/apt/lists/*
fc-cache -f
APT

# Node 24 from NodeSource (the observed nodejs package is a NodeSource build),
# with npm pinned to the observed 10.9.4. No pnpm and no global packages.
RUN curl -fsSL https://deb.nodesource.com/setup_24.x | bash - \
    && apt-get install -y --no-install-recommends nodejs \
    && npm install -g "npm@${NPM_VERSION}" \
    && npm cache clean --force \
    && rm -rf /var/lib/apt/lists/* \
    && node --version && npm --version

# Bun 1.4.4 and GitHub CLI 2.102.0, both installed outside apt on the machine.
RUN <<'TOOLS'
set -euo pipefail
arch=amd64

curl -fsSL "https://github.com/oven-sh/bun/releases/download/bun-v${BUN_VERSION}/bun-linux-x64.zip" -o /tmp/bun.zip
unzip -q /tmp/bun.zip -d /tmp
install -m 0755 /tmp/bun-linux-x64/bun /usr/local/bin/bun
rm -rf /tmp/bun.zip /tmp/bun-linux-x64

curl -fsSL "https://github.com/cli/cli/releases/download/v${GH_VERSION}/gh_${GH_VERSION}_linux_${arch}.tar.gz" -o /tmp/gh.tgz
tar -C /tmp -xzf /tmp/gh.tgz
install -m 0755 "/tmp/gh_${GH_VERSION}_linux_${arch}/bin/gh" /usr/local/bin/gh
rm -rf /tmp/gh.tgz "/tmp/gh_${GH_VERSION}_linux_${arch}"

bun --version
gh --version
TOOLS

# Python libraries observed in the system Python. Versions are the importable
# ones; a few come from Ubuntu packages on the real machine (e.g. pandas
# 2.1.4+dfsg), so PyPI pins here are the closest public equivalents.
RUN pip3 install --break-system-packages --no-cache-dir \
    numpy==1.26.4 \
    pandas==2.1.4 \
    scipy==1.11.4 \
    matplotlib==3.6.3 \
    seaborn==0.13.2 \
    plotly==5.15.0 \
    pillow==10.2.0 \
    openpyxl==3.1.2 \
    python-docx==1.1.0 \
    requests==2.31.0 \
    lxml==5.2.1 \
    PyYAML==6.0.1 \
    && python3 --version

# Match the machine layout: root user, HOME=/home/hatch, workspace inside it.
RUN install -d /home/hatch/workspace

COPY --chmod=0755 <<'INVENTORY' /usr/local/bin/muse-inventory
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' '== System =='
. /etc/os-release
printf '%s\n' "$PRETTY_NAME"
uname -srm
printf 'Logical CPUs visible: '; nproc
free -h | sed -n '1,3p'
df -hT / "$HOME" /tmp
printf 'Effective UID/GID: %s/%s (%s)\n' "$(id -u)" "$(id -g)" "$(id -un)"

printf '\n%s\n' '== Tools =='
for bin in node npm bun python3 gh git rg jq gcc g++ make ffmpeg soffice pdftotext sqlite3 tmux zip rsync sudo; do
    if command -v "$bin" >/dev/null; then
        version_arg=--version
        case "$bin" in
            pdftotext) version_arg=-v ;;
            zip) version_arg=-v ;;
        esac
        result=$("$bin" "$version_arg" 2>&1 || true)
        printf '%s: %s\n' "$bin" "${result%%$'\n'*}"
    else
        printf '%s: not installed\n' "$bin"
    fi
done
INVENTORY

WORKDIR /home/hatch/workspace
CMD ["bash"]
