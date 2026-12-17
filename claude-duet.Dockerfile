# syntax=docker/dockerfile:1.7
# ==============================================================================
# Dockerfile recreating the inspected Claude Code cloud container
# Source OS:  Ubuntu 24.04.5 LTS (noble), x86_64, Linux 6.18 (Firecracker microVM)
# Hardware:   4 vCPU (Intel Xeon @ 2.30GHz), 15 GiB RAM, ~252 GiB disk (~61 GiB free)
# User:       root
#
# Build:  docker build -t claude-cloud-env .
# Run:    docker run -it --rm claude-cloud-env
#         (add --privileged to use Docker-in-Docker, Postgres/Redis as services, etc.)
#
# Left out on purpose: the Anthropic-internal parts (environment runner, egress
# proxy/CA bundle, session tooling, the cu-desktop helper). They are not public
# and are not needed for a working dev box.
# ==============================================================================

FROM ubuntu:24.04

ARG DEBIAN_FRONTEND=noninteractive
ENV TZ=Etc/UTC \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    PIP_BREAK_SYSTEM_PACKAGES=1 \
    PIP_NO_CACHE_DIR=1

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# ------------------------------------------------------------------------------
# 1. Core utilities, build toolchain, debuggers, editors
# ------------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl wget gnupg gnupg2 lsb-release software-properties-common \
      apt-transport-https locales tzdata sudo less nano vim tmux \
      git git-lfs jq yq ripgrep bc file lsof psmisc procps strace zip unzip xz-utils bzip2 \
      netcat-openbsd iptables nftables age \
      build-essential gcc g++ make cmake ninja-build autoconf automake libtool m4 bison \
      pkg-config nasm patch shtool gdb valgrind \
      clang clang-format clang-tidy clang-tools-18 lld lldb llvm \
      libssl-dev zlib1g-dev libbz2-dev liblzma-dev libffi-dev libreadline-dev \
      libsqlite3-dev libncurses-dev libyaml-dev libgdbm-dev libdb-dev uuid-dev \
      libpng-dev libfreetype-dev libfontconfig-dev libcairo2-dev libglib2.0-dev \
      libx11-dev libxext-dev libxrender-dev \
    && rm -rf /var/lib/apt/lists/*

# ------------------------------------------------------------------------------
# 2. Python 3.11 / 3.12 / 3.13  (3.13 is the default `python3`, as on the source)
#    The source machine built 3.13 from source into /usr/local; the deadsnakes PPA
#    gives the same minor version.
# ------------------------------------------------------------------------------
RUN add-apt-repository -y ppa:deadsnakes/ppa && apt-get update && apt-get install -y --no-install-recommends \
      python3 python3-dev python3-venv python3-pip \
      python3.11 python3.11-dev python3.11-venv \
      python3.13 python3.13-dev python3.13-venv \
      python3-uno python3-gi python3-dbus \
    && ln -sf /usr/bin/python3.13 /usr/local/bin/python3 \
    && ln -sf /usr/bin/python3.13 /usr/local/bin/python \
    && curl -fsSL https://bootstrap.pypa.io/get-pip.py | python3.13 - "pip==24.0" \
    && rm -rf /var/lib/apt/lists/*

# uv (Python package/project manager)
RUN curl -LsSf https://astral.sh/uv/0.11.32/install.sh | sh
ENV PATH="/root/.local/bin:${PATH}"

# ------------------------------------------------------------------------------
# 3. Java 21, Maven 3.9.11, Gradle 8.14.3
# ------------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends openjdk-21-jdk ca-certificates-java \
    && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL https://archive.apache.org/dist/maven/maven-3/3.9.11/binaries/apache-maven-3.9.11-bin.tar.gz \
      | tar -xz -C /opt && ln -s /opt/apache-maven-3.9.11 /opt/maven \
 && curl -fsSL -o /tmp/gradle.zip https://services.gradle.org/distributions/gradle-8.14.3-bin.zip \
 && unzip -q /tmp/gradle.zip -d /opt && ln -s /opt/gradle-8.14.3 /opt/gradle && rm /tmp/gradle.zip
ENV PATH="/opt/maven/bin:/opt/gradle/bin:${PATH}"

# ------------------------------------------------------------------------------
# 4. Node.js 22 (default) + Node 24, with the same global npm tools
# ------------------------------------------------------------------------------
ARG NODE22=22.23.5
ARG NODE24=24.22.3
RUN for v in ${NODE22} ${NODE24}; do \
      major=${v%%.*}; \
      curl -fsSL https://nodejs.org/dist/v${v}/node-v${v}-linux-x64.tar.xz | tar -xJ -C /opt; \
      mv /opt/node-v${v}-linux-x64 /opt/node${major}; \
    done
ENV PATH="/opt/node22/bin:${PATH}"
RUN npm install -g npm@10.9.9 \
 && npm install -g \
      typescript@6.0.2 ts-node@10.9.2 eslint@10.1.0 prettier@3.8.1 \
      pnpm@10.28.0 yarn@1.22.22 nodemon@3.1.14 http-server@14.1.1 serve@14.2.6 \
      docx@9.7.1 playwright@1.63.0 chromedriver@147.0.0 \
      @anthropic-ai/claude-code

# Bun
RUN curl -fsSL https://bun.sh/install | bash -s "bun-v1.4.4"
ENV PATH="/root/.bun/bin:${PATH}"

# ------------------------------------------------------------------------------
# 5. Go 1.24.7 + golangci-lint 2.5.0
# ------------------------------------------------------------------------------
RUN curl -fsSL https://go.dev/dl/go1.24.7.linux-amd64.tar.gz | tar -xz -C /usr/local \
 && mv /usr/local/go /usr/local/go1.24.7 && ln -s /usr/local/go1.24.7 /usr/local/go
ENV PATH="/usr/local/go/bin:/root/go/bin:${PATH}"
RUN curl -sSfL https://raw.githubusercontent.com/golangci/golangci-lint/HEAD/install.sh \
      | sh -s -- -b /usr/local/bin v2.5.0

# ------------------------------------------------------------------------------
# 6. Rust 1.97.0 (rustup)
# ------------------------------------------------------------------------------
RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \
      | sh -s -- -y --profile default --default-toolchain 1.97.0
ENV PATH="/root/.cargo/bin:${PATH}"

# ------------------------------------------------------------------------------
# 7. Ruby 3.1.6 / 3.2.6 / 3.3.6 (built with ruby-build into /opt/ruby-X)
# ------------------------------------------------------------------------------
RUN git clone --depth 1 https://github.com/rbenv/ruby-build.git /tmp/ruby-build \
 && PREFIX=/usr/local /tmp/ruby-build/install.sh && rm -rf /tmp/ruby-build \
 && for v in 3.1.6 3.2.6 3.3.6; do ruby-build "$v" "/opt/ruby-$v"; done
ENV PATH="/opt/ruby-3.3.6/bin:${PATH}"

# ------------------------------------------------------------------------------
# 8. PHP 8.3 + Composer
# ------------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
      php8.3-cli php8.3-dev php8.3-curl php8.3-gd php8.3-intl php8.3-mbstring php8.3-mysql \
      php8.3-pgsql php8.3-sqlite3 php8.3-xml php8.3-zip php8.3-opcache php8.3-readline \
      php8.3-redis php8.3-igbinary \
    && rm -rf /var/lib/apt/lists/* \
    && curl -fsSL https://getcomposer.org/installer | php -- --install-dir=/usr/local/bin --filename=composer --version=2.8.12

# ------------------------------------------------------------------------------
# 9. Databases: PostgreSQL 16, Redis
# ------------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
      postgresql-16 postgresql-client-16 redis-server redis-tools \
    && rm -rf /var/lib/apt/lists/*

# ------------------------------------------------------------------------------
# 10. Docker Engine (CLI, buildx, compose); the daemon needs --privileged
# ------------------------------------------------------------------------------
RUN install -m 0755 -d /etc/apt/keyrings \
 && curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc \
 && echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu noble stable" \
      > /etc/apt/sources.list.d/docker.list \
 && apt-get update && apt-get install -y --no-install-recommends \
      docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin \
 && rm -rf /var/lib/apt/lists/*

# ------------------------------------------------------------------------------
# 11. GitHub CLI, Google Cloud SDK (gcloud / gsutil / bq), rclone
# ------------------------------------------------------------------------------
RUN curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
      -o /etc/apt/keyrings/githubcli-archive-keyring.gpg \
 && echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
      > /etc/apt/sources.list.d/github-cli.list \
 && curl -fsSL https://packages.cloud.google.com/apt/doc/apt-key.gpg | gpg --dearmor -o /etc/apt/keyrings/cloud.google.gpg \
 && echo "deb [signed-by=/etc/apt/keyrings/cloud.google.gpg] https://packages.cloud.google.com/apt cloud-sdk main" \
      > /etc/apt/sources.list.d/google-cloud-sdk.list \
 && apt-get update && apt-get install -y --no-install-recommends gh google-cloud-cli \
 && rm -rf /var/lib/apt/lists/* \
 && curl -fsSL https://rclone.org/install.sh | bash

# ------------------------------------------------------------------------------
# 12. Documents & media: LibreOffice, pandoc, ffmpeg, ImageMagick, poppler, vips
# ------------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
      libreoffice-writer libreoffice-calc libreoffice-impress libreoffice-draw \
      pandoc ffmpeg imagemagick poppler-utils libvips42t64 lp-solve libmagic1t64 \
      libpango-1.0-0 libpangocairo-1.0-0 libgdk-pixbuf-2.0-0 librsvg2-2 \
    && rm -rf /var/lib/apt/lists/*

# ------------------------------------------------------------------------------
# 13. Fonts (~49 families on the source machine)
# ------------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
      fontconfig fonts-crosextra-caladea fonts-crosextra-carlito fonts-dejavu-core \
      fonts-dejavu-mono fonts-freefont-ttf fonts-inter fonts-ipafont-gothic \
      fonts-jetbrains-mono fonts-liberation fonts-liberation2 fonts-noto-color-emoji \
      fonts-opensymbol fonts-tlwg-loma-otf fonts-unifont fonts-wqy-zenhei \
      xfonts-cyrillic xfonts-scalable \
    && fc-cache -f && rm -rf /var/lib/apt/lists/*

# ------------------------------------------------------------------------------
# 14. Virtual display / VNC (Xvfb, TigerVNC scraping server, xterm)
# ------------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
      xvfb xauth xterm x11-xkb-utils tigervnc-common tigervnc-scraping-server \
      libgl1-mesa-dri libgbm1 libnss3 libxss1 libasound2t64 \
    && rm -rf /var/lib/apt/lists/*

# ------------------------------------------------------------------------------
# 15. Browsers: Playwright Chromium + headless shell at /opt/pw-browsers
#     (the source machine also has Chrome for Testing 158 at /opt/google/chrome)
# ------------------------------------------------------------------------------
ENV PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers
RUN npx -y playwright@1.63.0 install --with-deps chromium \
 && npx -y @puppeteer/browsers install chrome@158 --path /opt/google-cft \
 && ln -sf "$(find /opt/google-cft -type f -name chrome -perm -u+x | head -1)" /usr/local/bin/google-chrome

# ------------------------------------------------------------------------------
# 16. Python packages (pinned to the versions observed via `pip list`)
# ------------------------------------------------------------------------------
RUN python3 -m pip install \
      "numpy==2.5.3" "pandas==3.0.5" "onnxruntime==1.29.0" \
      "openpyxl==3.1.5" "xlsxwriter==3.2.9" "python-docx==1.2.0" "python-pptx==1.0.2" \
      "pypdf==6.17.0" "pypdfium2==5.14.0" "pdfplumber==0.11.10" "pdfminer.six==20260107" \
      "reportlab==5.0.1" "pillow==13.0.0.post1" \
      "markitdown==0.1.7" "markdownify==1.2.3" "magika==0.6.3" \
      "beautifulsoup4==4.15.0" "lxml==6.1.3" "Jinja2==3.1.6" "defusedxml==0.7.1" \
      "requests==2.34.2" "urllib3==2.8.0" "anyio==4.15.1" \
      "pydantic==2.13.5" "starlette==1.7.0" "uvicorn==0.54.0" "sse-starlette==3.4.11" \
      "python-multipart==0.0.32" "python-dotenv==1.2.3" \
      "jsonschema==4.26.0" "PyYAML==6.0.3" "yq==3.1.0" "toml==0.10.2" \
      "cryptography==50.0.1" "PyJWT==2.15.0" "protobuf==7.36.1" \
      "pytest==9.1.1" "mypy==2.3.1" "Pygments==2.21.0" "conan==2.32.0" \
      "mcp==2.3.0" "claude-agent-sdk==0.2.172"

# ------------------------------------------------------------------------------
# 17. Workspace
# ------------------------------------------------------------------------------
WORKDIR /home/user
CMD ["/bin/bash"]