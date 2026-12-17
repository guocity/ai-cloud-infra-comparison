# syntax=docker/dockerfile:1.7
#
# Standalone Dockerfile recreating the public toolchain of the inspected Dot
# cloud workspace. No Compose file, local source files, or companion archive.
#
# OBSERVED CLOUD SHELL
#   Debian GNU/Linux 13 (trixie), Linux 6.18.64, x86_64
#   Intel Xeon Platinum 8573C, 9 visible logical CPUs, 9.7 GiB visible RAM
#   ext4 workspace: 20 GiB (~19 GiB free when inspected); no GPU device exposed
#   Node 24.24.0, npm 11.21.3, Python 3.12.16, uv 0.13.15, Tesseract 5.5.0
#
# OBSERVED MANAGED BROWSER (separate from the shell)
#   Google Chrome 156.0.8078.79 via live Client Hints
#   Linux desktop, x86/64-bit; 1363 x 936 CSS px at DPR 1 when inspected
#   Cloud shell's Chromium launcher had no runnable browser binary.
#   This image installs Debian Chromium and its matching driver/sandbox.
#   A Debian package checked on x86-64 reported 156.0.8078.149. The build
#   follows Debian security updates, so chromium --version is authoritative.
#   No ChatGPT browser controls, cookies, credentials, or managed egress copied.
#
# BUILD AND RUN
#   docker build --pull -f Dockerfile.dot-cloud -t dot-cloud .
#   mkdir -p workspace
#   docker run --rm -it --shm-size=1g -v "$PWD/workspace:/workspace" dot-cloud
#
#   Native arm64 is faster on Apple Silicon. For x86 parity, append
#   --platform linux/amd64 to BOTH docker build and docker run (before the
#   build context or image name). Docker uses the host/VM kernel, not 6.18.64.
#   Docker Desktop's resource limits and your disk/network are independent.
#
# OPTIONAL BUILD SWITCHES: --build-arg INSTALL_TEX=1 (adds TeX)
#   INSTALL_OFFICE=0, INSTALL_PYTHON_EXTRAS=0, INSTALL_DESKTOP=0 trim the image.
#   Python libraries are a selected snapshot; apt and transitive dependencies
#   remain live. Pin base digests and archive snapshots for reproducible bytes.
#
# QUICK CHECKS
#   docker run --rm dot-cloud dot-inventory
#   docker run --rm dot-cloud dot-document-smoke
#   docker run --rm --network none --shm-size=1g dot-cloud dot-browser-smoke
#
# DESKTOP (Docker Engine 28+ or current Docker Desktop, on your Mac only)
#   docker run -d --name dot-desktop --shm-size=1g -p 127.0.0.1:6080:6080 \
#     -v dot-browser-profile:/home/node/.local/state/dot-browser dot-cloud dot-desktop
#   docker logs dot-desktop
#   docker exec dot-desktop cat /tmp/dot-desktop/vnc-password
#   Open http://127.0.0.1:6080/vnc.html?autoconnect=1 and enter the password.
#   docker rm -f dot-desktop removes the container, not the profile volume.
#   The volume contains any browser state you create. Don't share or archive it.
#   Do not expose 6080 or 5900 on a public interface. The viewer is not TLS.
#   Chromium's sandbox stays on. If Docker blocks required user namespaces,
#   use the restrictive profile recommended by https://playwright.dev/docs/docker
#   per your host's policy. Don't use --privileged or --no-sandbox for the web.
#
# VALIDATION: Debian package names and Python wheel availability checked for
#   amd64/arm64; local syntax checked. A full container build was not available
#   in the cloud shell; its Chromium launch attempt was blocked by socket policy.

ARG NODE_IMAGE=node:24.24.0-trixie-slim
ARG UV_IMAGE=ghcr.io/astral-sh/uv:0.13.15
FROM ${UV_IMAGE} AS uv_dist
FROM ${NODE_IMAGE}

ARG PYTHON_VERSION=3.12.16
ARG PLAYWRIGHT_VERSION=1.66.0
ARG INSTALL_OFFICE=1
ARG INSTALL_TEX=0
ARG INSTALL_DESKTOP=1
ARG INSTALL_PYTHON_EXTRAS=1

LABEL org.opencontainers.image.title="Dot-like Debian cloud development workspace" \
      org.opencontainers.image.description="Single-file Debian 13 environment with document and browser tooling"

USER root
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ENV LANG=C.UTF-8 \
    TZ=Etc/UTC

# ------------------------------------------------------------------------------
# 1. Core system, command line, networking clients, and compilers
# ------------------------------------------------------------------------------
# All apt sections share one transaction/cache cleanup. Node/npm come from
# the base image; do not install the Debian nodejs/npm over that pair.
RUN <<'APT'
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
for value in "$INSTALL_OFFICE" "$INSTALL_TEX" "$INSTALL_DESKTOP" "$INSTALL_PYTHON_EXTRAS"; do
    case "$value" in 0|1) ;; *) echo 'Install switches must be 0 or 1' >&2; exit 2 ;; esac
done

core=(
    bash build-essential ca-certificates cmake curl file git git-lfs golang-go jq less
    make openssh-client openssl pkg-config procps python3 ripgrep rsync
    tini tmux tzdata unzip wget xz-utils zip
)

# ------------------------------------------------------------------------------
# 2. Documents, Office, LaTeX, OCR, barcodes, imaging, audio, and video
# ------------------------------------------------------------------------------
documents=(
    ffmpeg ghostscript imagemagick libmagic1t64 pandoc
    poppler-utils qpdf tesseract-ocr tesseract-ocr-eng tesseract-ocr-chi-sim
    tesseract-ocr-chi-tra tesseract-ocr-jpn zbar-tools
)
office=(libreoffice-writer libreoffice-calc libreoffice-impress pdftk-java)
tex=(texlive-fonts-recommended texlive-latex-base
     texlive-latex-recommended texlive-luatex texlive-pictures texlive-xetex)

# ------------------------------------------------------------------------------
# 3. Fonts, rasterization, CJK, and emoji
# ------------------------------------------------------------------------------
fonts=(
    fontconfig fonts-crosextra-caladea fonts-crosextra-carlito fonts-dejavu-core
    fonts-liberation fonts-noto-cjk fonts-noto-color-emoji fonts-noto-core
)

# ------------------------------------------------------------------------------
# 4. Chromium, WebDriver, and optional X11/noVNC desktop
# ------------------------------------------------------------------------------
browser=(chromium chromium-driver chromium-sandbox)
desktop=(novnc openbox websockify x11-utils x11vnc xauth xclip xdotool xvfb)

all=("${core[@]}" "${documents[@]}" "${fonts[@]}" "${browser[@]}")
if [[ $INSTALL_OFFICE == 1 ]]; then all+=("${office[@]}"); fi
if [[ $INSTALL_TEX == 1 ]]; then all+=("${tex[@]}"); fi
if [[ $INSTALL_DESKTOP == 1 ]]; then all+=("${desktop[@]}"); fi
apt-get update
apt-get install -y --no-install-recommends "${all[@]}"
rm -rf /var/lib/apt/lists/*
fc-cache -f
if [[ $INSTALL_DESKTOP == 1 ]]; then test -r /usr/share/novnc/vnc.html; fi
APT

# ------------------------------------------------------------------------------
# 5. Non-root workspace and isolated Python 3.12
# ------------------------------------------------------------------------------
# Debian's /usr/bin/python3 remains intact for system tools. User tasks use
# /opt/dot-venv/bin/python3. No global pip override or sudo in the runtime.
COPY --from=uv_dist /uv /uvx /usr/local/bin/
ENV HOME=/home/node \
    VIRTUAL_ENV=/opt/dot-venv \
    UV_PYTHON_INSTALL_DIR=/opt/dot-python \
    UV_NO_CACHE=1 \
    PATH=/opt/dot-venv/bin:${PATH} \
    CHROMIUM_PATH=/usr/bin/chromium \
    SCREEN_SIZE=1440x900x24

RUN install -d -o node -g node /workspace /opt/dot-python /opt/dot-venv \
    /home/node/.local/state/dot-browser
WORKDIR /workspace
USER node

# ------------------------------------------------------------------------------
# 6. Pinned Python package selection from the inspected environment
# ------------------------------------------------------------------------------
RUN <<'SETUP_PYTHON'
set -euo pipefail
uv python install --no-bin "$PYTHON_VERSION"
uv venv --python "$PYTHON_VERSION" --managed-python "$VIRTUAL_ENV"

if [[ $INSTALL_PYTHON_EXTRAS == 1 ]]; then
    requirements=$(mktemp)
    trap 'rm -f "$requirements"' EXIT
    cat > "$requirements" <<'REQUIREMENTS'
# Scientific, statistical, and plotting tools
numpy==2.3.5
pandas==2.2.3
scipy==1.17.0
matplotlib==3.10.8
seaborn==0.13.2
sympy==1.14.0
scikit-learn==1.8.0

# Spreadsheets, Word, slides, PDFs, HTML, and images
openpyxl==3.1.5
python-docx==1.2.0
python-pptx==1.0.2
pypdf==6.21.4
pypdfium2==5.13.0
pdfplumber==0.11.9
reportlab==4.4.10
Pillow==13.0.0
lxml==6.1.1

# Web, serialization, and API development
fastapi==0.141.1
uvicorn==0.52.1
httpx==0.28.1
pydantic==2.13.4
PyYAML==6.0.3
REQUIREMENTS
    uv pip install --only-binary :all: --python "$VIRTUAL_ENV/bin/python" -r "$requirements"
    uv pip check --python "$VIRTUAL_ENV/bin/python"
fi
python3 --version
SETUP_PYTHON

# ------------------------------------------------------------------------------
# 7. Browser automation and built-in diagnostics
# ------------------------------------------------------------------------------
# Playwright Core drives system Chromium; no second browser bundle is
# downloaded. The actual browser build can change with Debian apt updates.
USER root
RUN npm install --prefix /opt/browser-check --omit=dev --ignore-scripts \
        --no-audit --no-fund "playwright-core@${PLAYWRIGHT_VERSION}" \
    && npm cache clean --force \
    && node --version && npm --version && python3 --version && uv --version \
    && chromium --version && chromedriver --version \
    && tesseract --version

COPY --chmod=0755 <<'INVENTORY_SCRIPT' /usr/local/bin/dot-inventory
#!/usr/bin/env bash
set -euo pipefail

printf '%s\n' '== System =='
. /etc/os-release
printf '%s\n' "$PRETTY_NAME"
uname -srm
printf 'Logical CPUs visible: '; nproc
free -h | sed -n '1,2p'
df -hT /workspace
printf 'Effective UID/GID: %s/%s\n' "$(id -u)" "$(id -g)"

printf '\n%s\n' '== Container limits (cgroups v2; max means unbounded here) =='
for key in cpu.max memory.max pids.max; do
    if [[ -r /sys/fs/cgroup/$key ]]; then
        printf '%s: %s\n' "$key" "$(cat "/sys/fs/cgroup/$key")"
    fi
done

printf '\n%s\n' '== Development tools =='
for bin in node npm python3 uv git jq rg go pdftotext chromium chromedriver tesseract ffmpeg soffice pdflatex; do
    if command -v "$bin" >/dev/null; then
        version_arg=--version
        case "$bin" in pdftotext) version_arg=-v ;; ffmpeg) version_arg=-version ;; go) version_arg=version ;; esac
        result=$("$bin" "$version_arg" 2>&1 || true)
        printf '%s (%s): %s\n' "$bin" "$(command -v "$bin")" "${result%%$'\n'*}"
    else
        printf '%s: not included in this target\n' "$bin"
    fi
done

if command -v chromium >/dev/null; then
    printf '\n%s\n' '== Chromium Debian packages =='
    dpkg-query -W chromium chromium-sandbox 2>/dev/null ||
        printf '%s\n' 'Debian Chromium package metadata is missing.' 
fi
INVENTORY_SCRIPT

COPY --chmod=0755 <<'BROWSER_SMOKE' /usr/local/bin/dot-browser-smoke
#!/usr/bin/env node
'use strict';

// A deterministic browser exercise. The Compose smoke service has no
// network and mounts no host files, so it can run without visiting a site.
const fs = require('node:fs/promises');
const path = require('node:path');
const assert = require('node:assert/strict');
const { chromium } = require('/opt/browser-check/node_modules/playwright-core');

async function main() {
  const output = path.resolve(process.argv[2] || '/workspace/smoke');
  await fs.mkdir(output, { recursive: true });
  const browser = await chromium.launch({
    executablePath: process.env.CHROMIUM_PATH || '/usr/bin/chromium',
    headless: true,
    chromiumSandbox: true,
    timeout: 30000,
  });

  try {
    const context = await browser.newContext({
      viewport: { width: 1363, height: 936 },
      deviceScaleFactor: 1,
      locale: 'en-US',
      timezoneId: 'UTC',
    });
    const page = await context.newPage();
    await page.setContent(`<!doctype html>
      <meta charset="utf-8"><title>Dot Docker smoke test</title>
      <style>body{font:24px system-ui;margin:48px} h1{color:#134E4A}</style>
      <h1>Browser is working</h1>
      <p>Rendering check: 中文 · 日本語 · 🧪</p>
      <button id="test">Test interaction</button><output aria-live="polite"></output>
      <script>document.querySelector('button').onclick = () =>
        document.querySelector('output').textContent = ' interaction OK';
      </script>`);
    await page.getByRole('button', { name: 'Test interaction' }).click();
    assert.equal(await page.title(), 'Dot Docker smoke test');
    assert.equal((await page.locator('output').innerText()).trim(), 'interaction OK');
    await page.evaluate(() => document.fonts.ready.then(() => true));
    await page.screenshot({ path: path.join(output, 'smoke.png'), fullPage: true });
    await page.pdf({ path: path.join(output, 'smoke.pdf'), printBackground: true });
    const report = {
      browser: browser.version(),
      node: process.version,
      containerArchitecture: process.arch,
      runtime: await page.evaluate(() => ({
        userAgent: navigator.userAgent,
        language: navigator.language,
        viewport: [innerWidth, innerHeight],
        devicePixelRatio,
      })),
      checks: ['title', 'button interaction', 'PNG', 'PDF'],
    };
    await fs.writeFile(path.join(output, 'browser.json'), JSON.stringify(report, null, 2) + '\n');
    console.log(JSON.stringify(report, null, 2));
  } finally {
    await browser.close();
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
BROWSER_SMOKE

COPY --chmod=0755 <<'DESKTOP_SCRIPT' /usr/local/bin/dot-desktop
#!/usr/bin/env bash
set -Eeuo pipefail
umask 077

for command in Xvfb openbox x11vnc websockify; do
    command -v "$command" >/dev/null ||
        { echo 'Rebuild with INSTALL_DESKTOP=1 to use dot-desktop.' >&2; exit 1; }
done

if (( EUID == 0 )); then
    echo 'Desktop must run as the image’s non-root node user.' >&2
    exit 1
fi
if [[ ! ${SCREEN_SIZE:-} =~ ^[0-9]{3,4}x[0-9]{3,4}x(16|24)$ ]]; then
    echo 'SCREEN_SIZE must resemble 1440x900x24.' >&2
    exit 1
fi

runtime=/tmp/dot-desktop
rm -f /tmp/dot-desktop-ready
mkdir -p "$runtime"
chmod 0700 "$runtime"
export DISPLAY=:99 XAUTHORITY="$runtime/Xauthority"
export XDG_RUNTIME_DIR="$runtime/xdg"
mkdir -p "$XDG_RUNTIME_DIR"
password_file="$runtime/vnc-password"
profile="$HOME/.local/state/dot-browser"
mkdir -p "$profile"
test -w "$profile" || { echo 'Browser profile is not writable.' >&2; exit 1; }

pids=()
cleanup() {
    rm -f /tmp/dot-desktop-ready "$password_file" "$XAUTHORITY"
    if (( ${#pids[@]} )); then
        kill "${pids[@]}" 2>/dev/null || true
        wait "${pids[@]}" 2>/dev/null || true
    fi
}
trap cleanup EXIT
trap 'exit 143' TERM INT

wait_for() {
    local label=$1
    shift
    for ((attempt=0; attempt<100; attempt++)); do
        if "$@" >/dev/null 2>&1; then return; fi
        sleep 0.1
    done
    echo "Startup timed out: $label" >&2
    exit 1
}

touch "$XAUTHORITY"
xauth -f "$XAUTHORITY" add "$DISPLAY" MIT-MAGIC-COOKIE-1 "$(openssl rand -hex 16)"
Xvfb "$DISPLAY" -screen 0 "$SCREEN_SIZE" -nolisten tcp -auth "$XAUTHORITY" &
pids+=("$!")
wait_for 'Xvfb display' xdpyinfo -display "$DISPLAY"
openbox --sm-disable &
pids+=("$!")

# VNC authentication accepts at most eight significant characters. Generate a
# new secret on every start and keep it out of arguments, logs, and layers.
openssl rand -base64 6 > "$password_file"
x11vnc -display "$DISPLAY" -auth "$XAUTHORITY" -localhost -rfbport 5900 \
    -passwdfile "$password_file" -forever -shared &
pids+=("$!")
wait_for 'local VNC socket' bash -c 'true </dev/tcp/127.0.0.1/5900'

# Docker forwards the host's loopback port to this listener. Never publish 5900.
websockify --web=/usr/share/novnc 0.0.0.0:6080 127.0.0.1:5900 &
pids+=("$!")
wait_for 'noVNC viewer' curl -fsS http://127.0.0.1:6080/vnc.html

"$CHROMIUM_PATH" --user-data-dir="$profile" --no-first-run \
    --no-default-browser-check 'about:blank' &
browser_pid=$!
pids+=("$browser_pid")

# Check for early sandbox/profile failures and wait until the browser window
# appears (not just until the Chromium launch command has forked).
browser_window_ready() {
    kill -0 "$browser_pid" && xwininfo -root -tree | grep -Ei '[(]"chromium"|"Chromium"[)]' >/dev/null
}
wait_for 'Chromium window; check the logs for sandbox errors' browser_window_ready
printf '%s\n' "$browser_pid" > /tmp/dot-desktop-ready
echo 'Desktop ready. Read the local VNC password with docker exec dot-desktop.'
if wait -n "${pids[@]}"; then
    echo 'A desktop component exited.' >&2
    exit 1
else
    exit "$?"
fi
DESKTOP_SCRIPT

COPY --chmod=0755 <<'DOCUMENT_SMOKE' /usr/local/bin/dot-document-smoke
#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Generate a simple, dependency-free document and verify its content.
printf '# Dot document smoke\n' > "$tmp/test.md"
pandoc "$tmp/test.md" --metadata title=Dot --standalone -o "$tmp/test.html"
grep -q 'Dot document smoke' "$tmp/test.html"

if command -v soffice >/dev/null; then
    printf 'Dot document smoke\n' > "$tmp/office.txt"
    soffice "-env:UserInstallation=file://$tmp/office-profile" --headless \
        --convert-to pdf --outdir "$tmp" "$tmp/office.txt"
    qpdf --check "$tmp/office.pdf"
    pdftotext "$tmp/office.pdf" "$tmp/extracted.txt"
    grep -q 'Dot document smoke' "$tmp/extracted.txt"
fi

for language in eng chi_sim chi_tra jpn; do
    tesseract --list-langs | grep -qx "$language"
done
printf '%s\n' 'PASS: document conversion and OCR language packs.'
DOCUMENT_SMOKE

# ------------------------------------------------------------------------------
# 8. Run as the existing non-root node user (UID/GID 1000) in /workspace
# ------------------------------------------------------------------------------
# Nothing is published unless the operator supplies -p. Never publish VNC 5900.
USER node
WORKDIR /workspace
EXPOSE 6080
ENTRYPOINT ["/usr/bin/tini", "--"]
CMD ["bash"]
