# syntax=docker/dockerfile:1.7
#
# Standalone Dockerfile recreating the public toolchain of this Grok Bot computer.
# It does not copy the bot runtime, credentials, cookies, browser profile, or
# internal helper scripts.
#
# OBSERVED MACHINE (inspected Thursday, Dec 17, 2026)
#   Debian GNU/Linux 13.8 (trixie), Linux 6.12.115+, x86_64, KVM
#   Intel Xeon Processor, 8 visible logical CPUs, 15 GiB visible RAM, no swap
#   Root filesystem ext4 128 GiB; separate ext4 /workspace 125 GiB
#   No GPU device exposed
#   Desktop: Xfce pieces (xfwm4, xfce4-panel, xfce4-terminal, thunar) on Xvfb,
#     with picom, plank, x11vnc, and noVNC. Display observed at 1920x1200.
#   User: box, UID/GID 1000, passwordless sudo
#   Node 24.24.0, npm 11.21.2, pnpm 10.34.10, Bun 1.4.4
#   Python 3.13.5 (Debian), uv 0.13.8, Go 1.27.3, Rust/Cargo 1.85.1
#   gcc 14.2.0 (no g++, no make), Git 2.47.3, GitHub CLI 2.105.0
#   Google Chrome 157.0.8103.78 (held), LibreOffice 26.8.3.1, FFmpeg 7.1.6
#   poppler-utils 25.03.0, ripgrep 14.1.1, jq 1.7.1, PostgreSQL client 17.12
#   Playwright Core 1.59.1
#
# NOT PRESENT ON THE MACHINE
#   Docker, zip, rsync, make, g++, Tesseract, Pandoc, ImageMagick, qpdf,
#   Ghostscript, Java, TeX
#
# BUILD AND RUN
#   docker build -f Dockerfile -t grok-bot-computer .
#   mkdir -p workspace
#   docker run --rm -it --shm-size=1g -v "$PWD/workspace:/workspace" grok-bot-computer
#
#   The image is amd64 because Google Chrome's Linux deb used here is amd64.
#   On Apple Silicon, add --platform linux/amd64 to both build and run.
#   Docker uses the host kernel, not 6.12.115+, and Docker's own CPU, memory,
#   and disk limits, not the 8 CPUs, 15 GiB RAM, or disk sizes above.
#
# OPTIONAL BUILD SWITCHES
#   --build-arg INSTALL_DESKTOP=0   skip the Xfce/noVNC desktop packages
#   --build-arg INSTALL_CHROME=0    skip Google Chrome
#   --build-arg INSTALL_OFFICE=0    skip LibreOffice
#
# DESKTOP
#   docker run -d --name grok-bot-desktop --shm-size=1g \
#     -p 127.0.0.1:6080:6080 grok-bot-computer grok-desktop
#   docker logs grok-bot-desktop
#   docker exec grok-bot-desktop cat /tmp/grok-desktop/vnc-password
#   Open http://127.0.0.1:6080/vnc.html?autoconnect=1 and enter the password.
#   Do not publish 6080 or 5900 on a public interface. The viewer is not TLS.
#
# QUICK CHECK
#   docker run --rm grok-bot-computer grok-inventory

ARG NODE_IMAGE=node:24.24.0-trixie-slim
ARG UV_IMAGE=ghcr.io/astral-sh/uv:0.13.8
FROM ${UV_IMAGE} AS uv_dist
FROM ${NODE_IMAGE}

ARG INSTALL_OFFICE=1
ARG INSTALL_DESKTOP=1
ARG INSTALL_CHROME=1
ARG GO_VERSION=1.27.3
ARG GH_VERSION=2.105.0
ARG BUN_VERSION=1.4.4
ARG PNPM_VERSION=10.34.10
ARG NPM_VERSION=11.21.2
ARG PLAYWRIGHT_VERSION=1.59.1
ARG CHROME_VERSION=157.0.8103.78-1

LABEL org.opencontainers.image.title="Grok Bot computer toolchain" \
      org.opencontainers.image.description="Debian 13 recreation of the public tools on a Grok Bot computer"

USER root
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ENV LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    TZ=Etc/UTC \
    DEBIAN_FRONTEND=noninteractive

COPY --from=uv_dist /uv /uvx /usr/local/bin/

# Core CLI, compilers that are actually present, documents, fonts, Chrome deps,
# and the observed desktop stack. gcc is installed without build-essential,
# because make and g++ are not on the machine.
RUN <<'APT'
set -euo pipefail
for value in "$INSTALL_OFFICE" "$INSTALL_DESKTOP" "$INSTALL_CHROME"; do
    case "$value" in 0|1) ;; *) echo 'Install switches must be 0 or 1' >&2; exit 2 ;; esac
done

core=(
    bash binutils bubblewrap ca-certificates curl file gcc git gnupg iproute2 jq
    openssh-client patch postgresql-client procps psmisc ripgrep sudo tmux tzdata
    unzip wget xz-utils
    python3 python3-venv python3-pip
    cargo rustc
    ffmpeg poppler-utils
    fontconfig fonts-dejavu-core fonts-dejavu-mono fonts-droid-fallback
    fonts-liberation fonts-liberation-sans-narrow fonts-noto-cjk
    fonts-noto-color-emoji fonts-urw-base35
)

office=(libreoffice-writer libreoffice-calc libreoffice-impress libreoffice-draw)

desktop=(
    dbus dbus-x11 dbus-user-session dconf-cli desktop-file-utils
    gnome-keyring adwaita-icon-theme gnome-themes-extra hsetroot
    novnc picom plank thunar websockify wmctrl
    x11-utils x11-xserver-utils x11vnc xauth xdotool xdg-utils
    xfce4-panel xfce4-terminal xfwm4 xvfb
    libasound2t64 libnss3 libatk-bridge2.0-0t64 libgtk-3-0t64 libgbm1
)

all=("${core[@]}")
if [[ $INSTALL_OFFICE == 1 ]]; then all+=("${office[@]}"); fi
if [[ $INSTALL_DESKTOP == 1 ]]; then all+=("${desktop[@]}"); fi

apt-get update
apt-get install -y --no-install-recommends "${all[@]}"

if [[ $INSTALL_CHROME == 1 ]]; then
    install -d -m 0755 /etc/apt/keyrings
    curl -fsSL https://dl.google.com/linux/linux_signing_key.pub \
        | gpg --dearmor -o /etc/apt/keyrings/google-chrome.gpg
    echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/google-chrome.gpg] https://dl.google.com/linux/chrome/deb/ stable main" \
        > /etc/apt/sources.list.d/google-chrome.list
    apt-get update
    apt-get install -y --no-install-recommends "google-chrome-stable=${CHROME_VERSION}"
    apt-mark hold google-chrome-stable
fi

rm -rf /var/lib/apt/lists/*
fc-cache -f
APT

# Node tooling that sits beside the base Node 24.24.0.
# The machine's npm is 11.21.2. Pin that rather than whatever the base image ships.
RUN npm install -g "npm@${NPM_VERSION}" "bun@${BUN_VERSION}" \
        "docx@9.8.1" "pptxgenjs@4.0.1" "playwright-core@${PLAYWRIGHT_VERSION}" \
    && corepack enable \
    && corepack prepare "pnpm@${PNPM_VERSION}" --activate \
    && npm cache clean --force \
    && node --version && npm --version && pnpm --version && bun --version

# Go 1.27.3 and GitHub CLI 2.105.0, both installed outside apt on the machine.
RUN <<'LANGS'
set -euo pipefail
arch=amd64
curl -fsSL "https://go.dev/dl/go${GO_VERSION}.linux-${arch}.tar.gz" -o /tmp/go.tgz
tar -C /usr/local -xzf /tmp/go.tgz
ln -sf /usr/local/go/bin/go /usr/local/bin/go
ln -sf /usr/local/go/bin/gofmt /usr/local/bin/gofmt
rm -f /tmp/go.tgz

curl -fsSL "https://github.com/cli/cli/releases/download/v${GH_VERSION}/gh_${GH_VERSION}_linux_${arch}.tar.gz" -o /tmp/gh.tgz
tar -C /tmp -xzf /tmp/gh.tgz
install -m 0755 "/tmp/gh_${GH_VERSION}_linux_${arch}/bin/gh" /usr/local/bin/gh
rm -rf /tmp/gh.tgz "/tmp/gh_${GH_VERSION}_linux_${arch}"
go version
gh --version
LANGS

# Python libraries installed under /usr/local/lib/python3.13/dist-packages.
# Versions are the ones importable on the machine, which can be newer than the
# matching Debian python3-* packages.
RUN <<'PY'
set -euo pipefail
uv pip install --system --break-system-packages --only-binary :all: \
    beautifulsoup4==4.15.0 \
    certifi==2026.11.20 \
    charset-normalizer==3.5.3 \
    click==8.5.1 \
    cobble==0.1.4 \
    defusedxml==0.7.1 \
    et-xmlfile==2.0.0 \
    flatbuffers==26.12.11 \
    fonttools==4.65.0 \
    idna==3.22 \
    lxml==6.2.1 \
    magika==0.6.3 \
    mammoth==1.11.0 \
    markdownify==1.2.4 \
    markitdown==0.1.7 \
    numpy==2.5.5 \
    onnxruntime==1.32.0 \
    openpyxl==3.1.5 \
    packaging==26.4 \
    pandas==3.0.6 \
    pillow==13.0.0 \
    protobuf==7.37.0 \
    python-dateutil==4.0.0 \
    python-docx==1.2.0 \
    python-dotenv==1.2.4 \
    python-pptx==1.0.2 \
    requests==2.34.2 \
    soupsieve==4.1.5 \
    typing-extensions==4.16.0 \
    tzdata==2026.6 \
    urllib3==2.8.1 \
    xlsxwriter==3.3.6
python3 --version
PY

# Match the machine user: box, UID/GID 1000, passwordless sudo, home /home/box,
# working directory /workspace.
RUN if getent passwd 1000 >/dev/null; then userdel -r "$(getent passwd 1000 | cut -d: -f1)" || true; fi \
    && if getent group 1000 >/dev/null; then groupdel "$(getent group 1000 | cut -d: -f1)" || true; fi \
    && groupadd -g 1000 box \
    && useradd -m -u 1000 -g 1000 -s /bin/bash box \
    && echo 'box ALL=(ALL:ALL) NOPASSWD:ALL' > /etc/sudoers.d/box \
    && chmod 0440 /etc/sudoers.d/box \
    && install -d -o box -g box /workspace /home/box/.local/state/chrome \
    && chown box:box /home/box

COPY --chmod=0755 <<'INVENTORY' /usr/local/bin/grok-inventory
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' '== System =='
. /etc/os-release
printf '%s\n' "$PRETTY_NAME"
uname -srm
printf 'Logical CPUs visible: '; nproc
free -h | sed -n '1,2p'
df -hT / /workspace
printf 'Effective UID/GID: %s/%s (%s)\n' "$(id -u)" "$(id -g)" "$(id -un)"

printf '\n%s\n' '== Tools =='
for bin in node npm pnpm bun python3 uv go gh git rg jq gcc rustc cargo ffmpeg soffice google-chrome pdftotext psql sudo; do
    if command -v "$bin" >/dev/null; then
        version_arg=--version
        case "$bin" in
            pdftotext) version_arg=-v ;;
            go) version_arg=version ;;
        esac
        result=$("$bin" "$version_arg" 2>&1 || true)
        printf '%s: %s\n' "$bin" "${result%%$'\n'*}"
    else
        printf '%s: not installed\n' "$bin"
    fi
done
printf 'playwright-core: '
playwright-core --version 2>/dev/null || printf 'not installed\n'
INVENTORY

COPY --chmod=0755 <<'DESKTOP' /usr/local/bin/grok-desktop
#!/usr/bin/env bash
set -Eeuo pipefail
umask 077

for command in Xvfb xfwm4 x11vnc websockify; do
    command -v "$command" >/dev/null ||
        { echo 'Rebuild with INSTALL_DESKTOP=1 to use grok-desktop.' >&2; exit 1; }
done
if (( EUID == 0 )); then
    echo 'Desktop must run as the non-root box user.' >&2
    exit 1
fi

runtime=/tmp/grok-desktop
rm -rf "$runtime"
mkdir -p "$runtime"
chmod 0700 "$runtime"
export DISPLAY=:99 XAUTHORITY="$runtime/Xauthority"
password_file="$runtime/vnc-password"

pids=()
cleanup() {
    if (( ${#pids[@]} )); then
        kill "${pids[@]}" 2>/dev/null || true
        wait "${pids[@]}" 2>/dev/null || true
    fi
}
trap cleanup EXIT
trap 'exit 143' TERM INT

touch "$XAUTHORITY"
xauth -f "$XAUTHORITY" add "$DISPLAY" MIT-MAGIC-COOKIE-1 "$(openssl rand -hex 16)"
Xvfb "$DISPLAY" -screen 0 1920x1200x24 -nolisten tcp -auth "$XAUTHORITY" &
pids+=("$!")
for _ in $(seq 1 100); do xdpyinfo -display "$DISPLAY" >/dev/null 2>&1 && break; sleep 0.1; done

xfwm4 --compositor=off &
pids+=("$!")
command -v xfce4-panel >/dev/null && { xfce4-panel & pids+=("$!"); }
command -v picom >/dev/null && { picom --backend xrender & pids+=("$!"); }
command -v plank >/dev/null && { plank & pids+=("$!"); }

openssl rand -base64 6 > "$password_file"
chmod 0600 "$password_file"
x11vnc -display "$DISPLAY" -auth "$XAUTHORITY" -localhost -rfbport 5900 \
    -passwdfile "$password_file" -forever -shared &
pids+=("$!")

websockify --web=/usr/share/novnc 0.0.0.0:6080 127.0.0.1:5900 &
pids+=("$!")

if command -v google-chrome >/dev/null; then
    google-chrome --user-data-dir="$HOME/.local/state/chrome" --no-first-run \
        --no-default-browser-check about:blank &
    pids+=("$!")
fi

echo 'Desktop ready. Read the local VNC password with: docker exec grok-bot-desktop cat /tmp/grok-desktop/vnc-password'
wait -n "${pids[@]}"
DESKTOP

# openssl is used by the desktop password helper; install it if the slim image lacks it.
RUN apt-get update && apt-get install -y --no-install-recommends openssl \
    && rm -rf /var/lib/apt/lists/*

USER box
WORKDIR /workspace
ENV HOME=/home/box \
    PATH=/usr/local/go/bin:/usr/local/bin:/usr/bin:/bin
EXPOSE 6080
CMD ["bash"]
