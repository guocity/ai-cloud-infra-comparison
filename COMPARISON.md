# AI Cloud Computer Infrastructure Comparison

> **As of December 17, 2026** — Hardware specs, OS images, runtimes, and preinstalled packages in these managed cloud environments may change over time.

A side-by-side comparison of the hardware specs, OS environments, runtimes, system packages, browsers, and Python libraries across all 5 inspected AI cloud computer Dockerfiles in this repository:

- **Claude Duet** ([claude-duet.Dockerfile](./claude-duet.Dockerfile)) — Claude Code cloud container
- **Codex Dot** ([codex-dot.Dockerfile](./codex-dot.Dockerfile)) — Dot cloud workspace
- **Gemini** ([gemini.Dockerfile](./gemini.Dockerfile)) — Inspected cloud VM environment (`spark`)
- **Grok Bot** ([grok-bot.Dockerfile](./grok-bot.Dockerfile)) — Grok Bot computer (`box`)
- **Muse Computer** ([muse-computer.Dockerfile](./muse-computer.Dockerfile)) — Muse computer (`hatch`)

---

## 1. Hardware, OS & Runtime Environment

| Spec | Claude Duet | Codex Dot | Gemini | Grok Bot | Muse Computer |
|---|---|---|---|---|---|
| **Observed OS** | Ubuntu 24.04.5 LTS (`noble`) | Debian 13 (`trixie`) | Debian 12 (`bookworm`) | Debian 13.8 (`trixie`) | Ubuntu 24.04.5 LTS (`noble`) |
| **Docker Base Image** | `ubuntu:24.04` | `node:24.24.0-trixie-slim` + `uv:0.13.15` | `debian:bookworm-slim` | `node:24.24.0-trixie-slim` + `uv:0.13.8` | `ubuntu:24.04` |
| **Kernel / Virtualization** | Linux 6.18 (Firecracker microVM) | Linux 6.18.64 | Linux 6.12.105+ | Linux 6.12.115+ (KVM) | Linux 7.0.0-57-generic |
| **Architecture** | `x86_64` | `x86_64` | `x86_64` | `x86_64` | `x86_64` |
| **CPU** | 4 vCPU (Intel Xeon @ 2.30 GHz) | 9 logical CPUs (Intel Xeon Platinum 8573C) | 2 vCPU (Intel Xeon Platinum 8481C) | 8 logical CPUs (Intel Xeon) | 4 vCPUs (AMD EPYC 9D25) |
| **RAM** | 15 GiB | 9.7 GiB | 7.8 GiB | 15 GiB | 7.8 GiB |
| **Swap** | Not reported | Not reported | Not reported | None | 1.0 GiB |
| **Storage / Disk** | ~252 GiB (~61 GiB free) | 20 GiB ext4 `/workspace` (~19 GiB free) | 4 GiB `/` + 19 GiB `/working_dir` | 128 GiB ext4 `/` + 125 GiB ext4 `/workspace` | 150 GB btrfs home + 7.5 GB overlay `/` + 512 MB tmpfs `/tmp` |
| **GPU** | None exposed | None exposed | None exposed | None exposed | None exposed |
| **Default User** | `root` (UID 0) | `node` (UID/GID 1000, no sudo) | `spark` (UID/GID 1235) | `box` (UID/GID 1000, passwordless sudo) | `root` (UID/GID 0, `HOME=/home/hatch`) |
| **Workspace Directory** | `/home/user` | `/workspace` | `/working_dir` | `/workspace` | `/home/hatch/workspace` |
| **Init / Entrypoint** | `/bin/bash` | `/usr/bin/tini --` → `bash` | `/bin/bash` | `bash` | `bash` |
| **Desktop / GUI Stack** | Xvfb, TigerVNC scraping server, `xterm` | Optional Xvfb + Openbox + `x11vnc` + `noVNC` (`1440x900x24`) | TigerVNC standalone server, `stterm`, `feh`, X11 tools | Xvfb + Xfce (`xfwm4`, `xfce4-panel`, `xfce4-terminal`, `thunar`) + `picom`, `plank`, `x11vnc`, `noVNC` (`1920x1200`) | None (headless shell) |
| **Helper Scripts Included** | None | `dot-inventory`, `dot-browser-smoke`, `dot-document-smoke`, `dot-desktop` | None | `grok-inventory`, `grok-desktop` | `muse-inventory` |

---

## 2. Programming Languages, Runtimes & Package Managers

| Tool / Runtime | Claude Duet | Codex Dot | Gemini | Grok Bot | Muse Computer |
|---|---|---|---|---|---|
| **Python** | 3.11, 3.12, **3.13** (default) | **3.12.16** (`uv` venv) + system `python3` | **3.11.2** (Debian) | **3.13.5** (Debian) | **3.12.3** (Ubuntu) |
| **pip / uv** | `pip 24.0`, `uv 0.11.32` | `uv 0.13.15` | `pip 24.2` (no `uv`) | `pip`, `uv 0.13.8` | `pip 24.0` (no `uv`) |
| **Node.js** | **22.23.5** (default) + **24.22.3** | **24.24.0** | **18.x** (Debian) | **24.24.0** | **24.22.1** (NodeSource) |
| **npm / pnpm / yarn** | `npm 10.9.9`, `pnpm 10.28.0`, `yarn 1.22.22` | `npm 11.21.3` | `npm 9.2.x` | `npm 11.21.2`, `pnpm 10.34.10` | `npm 10.9.4` |
| **Bun** | `1.4.4` | — | — | `1.4.4` | `1.4.4` |
| **Go** | `1.24.7` + `golangci-lint 2.5.0` | `golang-go` (Debian) | — | `1.27.3` | — |
| **Rust / Cargo** | `1.97.0` (`rustup`) | — | — | `1.85.1` (Debian `rustc`/`cargo`) | — |
| **C / C++ & Build** | `build-essential`, `gcc`, `g++`, `make`, `cmake`, `ninja-build`, `autotools`, `nasm`, `clang`/`llvm`/`lldb`/`lld`, `gdb`, `valgrind`, `conan` | `build-essential`, `make`, `cmake`, `pkg-config` | `build-essential` | `gcc 14.2.0`, `binutils` (**no `g++` or `make`**) | `gcc`/`g++ 13.3.0`, `make 4.3`, `binutils` |
| **Java / JVM** | OpenJDK 21, Maven `3.9.11`, Gradle `8.14.3` | Transitive only (`pdftk-java`) | OpenJDK 17 (transitive via `pdftk-java`) | — | — |
| **Ruby** | `3.1.6`, `3.2.6`, **`3.3.6`** (default) | — | — | — | — |
| **PHP** | `8.3` (CLI + 14 extensions) + Composer `2.8.12` | — | — | — | — |

### Global npm Packages

| Computer | Global npm Packages |
|---|---|
| **Claude Duet** | `typescript@6.0.2`, `ts-node@10.9.2`, `eslint@10.1.0`, `prettier@3.8.1`, `pnpm@10.28.0`, `yarn@1.22.22`, `nodemon@3.1.14`, `http-server@14.1.1`, `serve@14.2.6`, `docx@9.7.1`, `playwright@1.63.0`, `chromedriver@147.0.0`, `@anthropic-ai/claude-code` |
| **Codex Dot** | `playwright-core@1.66.0` (installed under `/opt/browser-check`) |
| **Gemini** | None |
| **Grok Bot** | `bun@1.4.4`, `docx@9.8.1`, `pptxgenjs@4.0.1`, `playwright-core@1.59.1` |
| **Muse Computer** | None |

---

## 3. Browsers, Databases, Cloud & System CLI Tools

| Category / Tool | Claude Duet | Codex Dot | Gemini | Grok Bot | Muse Computer |
|---|---|---|---|---|---|
| **Browser Binary** | Playwright Chromium + Chrome for Testing `158` | Debian `chromium` (observed managed: Chrome `156.0.8078.79`) | Debian `chromium` (symlinked as `google-chrome`) | `google-chrome-stable` `157.0.8103.78-1` (held) | None in shell (managed Chromium is external) |
| **Browser Automation** | `playwright@1.63.0`, `chromedriver@147.0.0` | `playwright-core@1.66.0`, `chromium-driver`, `chromium-sandbox` | `chromium-driver`, `python3-selenium` | `playwright-core@1.59.1` | None |
| **Databases** | PostgreSQL 16 (server + client), Redis (server + tools) | — | — | PostgreSQL client (`17.12`) | `sqlite3` (`3.45.1`) |
| **Docker** | Full Docker Engine (`docker-ce`, `buildx`, `compose`) | — | — | — | — |
| **Git & GitHub CLI** | `git`, `git-lfs`, `gh` | `git`, `git-lfs` | `git` | `git 2.47.3`, `gh 2.105.0` | `git 2.43.0`, `gh 2.102.0` |
| **Cloud / Transfer** | `google-cloud-cli` (`gcloud`/`gsutil`/`bq`), `rclone` | `rsync` | — | — | `rsync 3.2.7` |
| **Search & Data CLI** | `ripgrep`, `jq`, `yq`, `bc` | `ripgrep`, `jq` | `jq` | `ripgrep 14.1.1`, `jq 1.7.1` | `ripgrep 14.1.0`, `jq 1.7` |
| **Shell / Multiplexer / Editors** | `tmux`, `vim`, `nano`, `less` | `tmux`, `less` | `tmux` | `tmux` | `tmux 3.4` |
| **Archives** | `zip`, `unzip`, `xz-utils`, `bzip2` | `zip`, `unzip`, `xz-utils` | `unzip` | `unzip`, `xz-utils` (no `zip`) | `zip`, `unzip`, `xz-utils` |
| **Sandboxing / Net / Sys** | `iptables`, `nftables`, `netcat-openbsd`, `lsof`, `strace`, `age` | `openssh-client`, `openssl` | `bubblewrap`, `fuse3`, `socat`, `openssh-client` | `bubblewrap`, `iproute2`, `openssh-client`, `openssl` | `iproute2`, `openssh-client`, `openssl` |

---

## 4. Document, Office, Media, LaTeX & OCR Packages

| Tool / Capability | Claude Duet | Codex Dot | Gemini | Grok Bot | Muse Computer |
|---|---|---|---|---|---|
| **LibreOffice** | Writer, Calc, Impress, Draw | Writer, Calc, Impress (optional) | `libreoffice-nogui` | Writer, Calc, Impress, Draw (optional) | Writer, Calc, Impress, Draw (optional) |
| **FFmpeg** | Yes (Ubuntu) | Yes (Debian) | Yes (Debian) | Yes (`7.1.6`) | Yes (`8.1.2` custom on host) |
| **Poppler (`pdftotext`, etc.)** | Yes | Yes | Yes | Yes (`25.03.0`) | Yes (`24.02.0`) |
| **Pandoc** | Yes | Yes | — | — | — |
| **ImageMagick** | Yes | Yes | — | — | — |
| **Ghostscript** | — | Yes | Yes | — | — |
| **qpdf** | — | Yes | Yes | — | — |
| **pdftk-java** | — | Yes (with Office) | Yes | — | — |
| **LaTeX / TeX Live** | — | Optional (`INSTALL_TEX=1`, includes XeTeX & LuaTeX) | Yes (base, recommended, LuaTeX, pictures) | — | — |
| **Tesseract OCR** | — | Yes (`5.5.0`: `eng`, `chi-sim`, `chi-tra`, `jpn`) | Yes (`eng`) | — | — |
| **Barcodes (`zbar-tools`)** | — | Yes | Yes | — | — |
| **Other Media/Doc Libs** | `libvips42t64`, `lp-solve`, `libpango`, `librsvg2` | `libmagic1t64` | `libmagic1`, `libpango`, `libzbar0` | — | — |
| **Fonts** | ~49 families (Inter, JetBrains Mono, Liberation, DejaVu, CJK, Emoji, Crosextra) | Noto Core/CJK/Emoji, Liberation, DejaVu, Crosextra | ~408 families on host (Inter, Noto Core/CJK/Emoji, DejaVu, Crosextra) | Noto CJK/Emoji, Liberation, DejaVu, Droid, URW Base35 | Noto CJK/Emoji, Liberation, DejaVu |

---

## 5. Installed Python Packages Matrix

Versions listed are the pinned versions in each Dockerfile (`—` means not explicitly installed).

### Data Science, Math & ML

| Package | Claude Duet | Codex Dot | Gemini | Grok Bot | Muse Computer |
|---|---|---|---|---|---|
| `numpy` | `2.5.3` | `2.3.5` | `2.1.3` | `2.5.5` | `1.26.4` |
| `pandas` | `3.0.5` | `2.2.3` | `2.2.3` | `3.0.6` | `2.1.4` |
| `scipy` | — | `1.17.0` | `1.15.2` | — | `1.11.4` |
| `matplotlib` | — | `3.10.8` | `3.10.1` | — | `3.6.3` |
| `seaborn` | — | `0.13.2` | `0.13.2` | — | `0.13.2` |
| `plotly` | — | — | — | — | `5.15.0` |
| `sympy` | — | `1.14.0` | `1.13.3` | — | — |
| `scikit-learn` | — | `1.8.0` | — | — | — |
| `onnxruntime` | `1.29.0` | — | `1.32.0` | `1.32.0` | — |
| `pyarrow` / `fastparquet` | — | — | `26.0.1` / `2026.11.0` | — | — |
| `ortools` | — | — | `9.14.6206` | — | — |
| `geopandas` / `shapely` / `pyproj` / `pyogrio` | — | — | `1.0.1` / `2.1.2` / `3.7.2` / `0.12.1` | — | — |

### Office, PDF, HTML & Document Processing

| Package | Claude Duet | Codex Dot | Gemini | Grok Bot | Muse Computer |
|---|---|---|---|---|---|
| `openpyxl` | `3.1.5` | `3.1.5` | `3.1.5` | `3.1.5` | `3.1.2` |
| `xlsxwriter` | `3.2.9` | — | `3.2.9` | `3.3.6` | — |
| `xlrd` | — | — | `2.0.1` | — | — |
| `python-docx` | `1.2.0` | `1.2.0` | `1.1.2` | `1.2.0` | `1.1.0` |
| `python-pptx` | `1.0.2` | `1.0.2` | `1.0.2` | `1.0.2` | — |
| `pypdf` | `6.17.0` | `6.21.4` | `7.2.0` (+ `PyPDF2 3.0.1`) | — | — |
| `pypdfium2` | `5.14.0` | `5.13.0` | `5.15.2` | — | — |
| `pdfplumber` | `0.11.10` | `0.11.9` | `0.11.9` | — | — |
| `pdfminer.six` | `20260107` | — | `20251230` | — | — |
| `pdf2image` | — | — | `1.17.1` | — | — |
| `reportlab` | `5.0.1` | `4.4.10` | `4.3.1` | — | — |
| `fpdf` / `fpdf2` | — | — | `1.7.2` / `2.9.0` | — | — |
| `weasyprint` | — | — | `70.0` | — | — |
| `PyLaTeX` | — | — | `1.4.2` | — | — |
| `EbookLib` | — | — | `0.20` | — | — |
| `markitdown` | `0.1.7` | — | `0.1.7` | `0.1.7` | — |
| `markdownify` | `1.2.3` | — | `1.2.4` | `1.2.4` | — |
| `magika` | `0.6.3` | — | `0.6.3` | `0.6.3` | — |
| `mammoth` | — | — | — | `1.11.0` | — |
| `beautifulsoup4` | `4.15.0` | — | `4.15.0` | `4.15.0` | — |
| `lxml` | `6.1.3` | `6.1.1` | `5.3.1` | `6.2.1` | `5.2.1` |
| `Jinja2` | `3.1.6` | — | `3.1.6` | — | — |
| `defusedxml` | `0.7.1` | — | `0.7.1` | `0.7.1` | — |

### Imaging, Video, Audio & OCR

| Package | Claude Duet | Codex Dot | Gemini | Grok Bot | Muse Computer |
|---|---|---|---|---|---|
| `pillow` | `13.0.0.post1` | `13.0.0` | `11.1.0` (+ `pillow-heif 1.8.1`) | `13.0.0` | `10.2.0` |
| `opencv-python` | — | — | `4.11.0.86` | — | — |
| `imageio` / `moviepy` / `pydub` | — | — | `2.37.0` / `2.2.1` / `0.25.1` | — | — |
| `pytesseract` / `pyzbar` | — | — | `0.3.13` / `0.1.9` | — | — |

### Web, APIs, Networking & Developer Tools

| Package | Claude Duet | Codex Dot | Gemini | Grok Bot | Muse Computer |
|---|---|---|---|---|---|
| `fastapi` | — | `0.141.1` | `0.139.2` | — | — |
| `uvicorn` | `0.54.0` | `0.52.1` | `0.35.0` | — | — |
| `starlette` | `1.7.0` (+ `sse-starlette 3.4.11`) | — | `1.10.0` | — | — |
| `pydantic` | `2.13.5` | `2.13.4` | `2.13.5` | — | — |
| `requests` | `2.34.2` | — | `2.32.5` | `2.34.2` | `2.31.0` |
| `httpx` | — | `0.28.1` | `0.23.3` | — | — |
| `anyio` | `4.15.1` | — | `4.14.2` | — | — |
| `websockets` / `grpcio` | — | — | `17.2` / `1.76.0` | — | — |
| `protobuf` | `7.36.1` | — | `6.31.1` | `7.37.0` | — |
| `PyYAML` | `6.0.3` | `6.0.3` | `6.0` | — | `6.0.1` |
| `python-dotenv` | `1.2.3` | — | `1.2.4` | `1.2.4` | — |
| `jsonschema` | `4.26.0` | — | `4.23.0` | — | — |
| `cryptography` / `PyJWT` | `50.0.1` / `2.15.0` | — | — | — | — |
| `pytest` / `mypy` / `conan` | `9.1.1` / `2.3.1` / `2.32.0` | — | — | — | — |
| `mcp` / `claude-agent-sdk` | `2.3.0` / `0.2.172` | — | — | — | — |
| `rich` / `tqdm` / `click` | — | — | `14.2.0` / `4.70.1` / `8.5.1` | `click 8.5.1` | — |

---

## 6. Key Takeaways by Environment

- **Claude Duet**: By far the **broadest polyglot developer workstation** — the only environment with Java/Maven/Gradle, Ruby, PHP, PostgreSQL & Redis servers, Docker-in-Docker, `gcloud`/`rclone`, Clang/LLVM/Valgrind, and `mcp`/`claude-agent-sdk`. Runs as `root` on a Firecracker microVM with 4 vCPUs, 15 GiB RAM, and ~252 GiB disk.
- **Codex Dot**: **Highest CPU count (9 logical CPUs)** and **strongest security hygiene** (non-root `node` user without `sudo`, `tini` init, isolated `uv` virtualenv, Chromium sandbox kept on). Balanced for web/API dev (`fastapi`, `playwright-core`), data science (`scikit-learn`, `scipy`, `matplotlib`), and multi-language OCR/documents (`tesseract` CJK+JP+EN, `pandoc`, optional TeX).
- **Gemini**: **Smallest compute footprint** (2 vCPUs, 7.8 GiB RAM, 23 GiB total disk) and oldest OS/Node/Python base (`bookworm`, Node 18, Python 3.11), yet has the **deepest Python data, geospatial, media, and document library stack** (`geopandas`, `ortools`, `pyarrow`, `opencv-python`, `moviepy`, `weasyprint`, `PyLaTeX`, `pytesseract`, `grpcio`).
- **Grok Bot**: **Strongest general compute + desktop combo** (8 logical CPUs, 15 GiB RAM, 253 GiB total disk across `/` and `/workspace`, full Xfce desktop + noVNC at 1920x1200, real `google-chrome-stable`). Modern runtimes (Node 24, Bun, pnpm, Python 3.13, `uv`, Go 1.27, Rust 1.85), though notably missing `g++`, `make`, `zip`, `rsync`, Pandoc, and LaTeX.
- **Muse Computer**: **Leanest, most minimal headless environment** (AMD EPYC 4 vCPUs, 7.8 GiB RAM + 1 GiB swap, 150 GB btrfs home, newest kernel 7.0.0). Focused on core Python 3.12 data analysis (`numpy`, `pandas`, `scipy`, `matplotlib`, `seaborn`, `plotly`), Node 24/Bun, C/C++, LibreOffice, and FFmpeg — no local browser, no desktop, no Go/Rust/Java, and no `uv`.
