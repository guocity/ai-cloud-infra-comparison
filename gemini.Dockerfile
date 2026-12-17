# Dockerfile recreating the inspected cloud VM environment
# Source OS: Debian GNU/Linux 12 (bookworm), x86_64, Linux 6.12.105+
# Hardware reference: 2 vCPU (Intel Xeon Platinum 8481C), 7.8 GiB RAM, 4 GiB / + 19 GiB /working_dir

FROM debian:bookworm-slim

ENV DEBIAN_FRONTEND=noninteractive \
    TZ=Etc/UTC \
    PIP_BREAK_SYSTEM_PACKAGES=1 \
    PIP_NO_CACHE_DIR=1

# ------------------------------------------------------------------------------
# 1. Core utilities, networking, sandboxing & build essentials
# ------------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
    apt-transport-https \
    apt-utils \
    bash \
    bubblewrap \
    build-essential \
    ca-certificates \
    curl \
    fuse3 \
    git \
    gnupg2 \
    jq \
    openssh-client \
    openssl \
    shared-mime-info \
    socat \
    sudo \
    tmux \
    unzip \
    wget \
    && rm -rf /var/lib/apt/lists/*

# ------------------------------------------------------------------------------
# 2. Runtimes & compilers (Python 3.11, Node.js 18 / npm 9, OpenJDK 17)
# ------------------------------------------------------------------------------
# Note: Debian bookworm provides Python 3.11.2, Node.js 18.x, npm 9.2.x, and OpenJDK 17.
RUN apt-get update && apt-get install -y --no-install-recommends \
    nodejs \
    npm \
    python3 \
    python3-absl \
    python3-aiofiles \
    python3-aiortc \
    python3-fastapi \
    python3-multipart \
    python3-pil \
    python3-pip \
    python3-pydantic \
    python3-selenium \
    python3-uvicorn \
    python3-xlib \
    && rm -rf /var/lib/apt/lists/*

# ------------------------------------------------------------------------------
# 3. Document, PDF, Office, LaTeX, OCR, Barcode & Media tools
# ------------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
    ffmpeg \
    fontconfig \
    ghostscript \
    libgdk-pixbuf-2.0-0 \
    libmagic1 \
    libpango-1.0-0 \
    libpangocairo-1.0-0 \
    libreoffice-nogui \
    libzbar0 \
    pdftk-java \
    poppler-utils \
    qpdf \
    tesseract-ocr \
    tesseract-ocr-eng \
    texlive-fonts-recommended \
    texlive-latex-base \
    texlive-latex-recommended \
    texlive-luatex \
    texlive-pictures \
    zbar-tools \
    && rm -rf /var/lib/apt/lists/*

# ------------------------------------------------------------------------------
# 4. Fonts (408 font families available on the source VM)
# ------------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
    fonts-crosextra-caladea \
    fonts-crosextra-carlito \
    fonts-dejavu-core \
    fonts-inter \
    fonts-noto-cjk \
    fonts-noto-color-emoji \
    fonts-noto-core \
    && fc-cache -fv \
    && rm -rf /var/lib/apt/lists/*

# ------------------------------------------------------------------------------
# 5. Browser, GUI, X11 & VNC tooling (matching manual apt packages)
# ------------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
    chromium \
    chromium-driver \
    dmz-cursor-theme \
    feh \
    stterm \
    tigervnc-common \
    tigervnc-standalone-server \
    x11-xserver-utils \
    xclip \
    xdotool \
    && ln -sf /usr/bin/chromium /usr/bin/google-chrome \
    && rm -rf /var/lib/apt/lists/*

# ------------------------------------------------------------------------------
# 6. Python packages (pip)
# ------------------------------------------------------------------------------
# Upgrades pip to 24.2 and installs key pinned libraries observed via `pip list`.
# Note: Some packages on the host VM (e.g., dbus-python, PyGObject, pycups, pysmbc)
# come from Debian system packages; install their dev headers if compiling via pip.
RUN python3 -m pip install --upgrade "pip==24.2" "setuptools==80.9.0" "wheel==0.45.1" && \
    python3 -m pip install \
    # Data, scientific computing & optimization
    "numpy==2.1.3" \
    "pandas==2.2.3" \
    "scipy==1.15.2" \
    "sympy==1.13.3" \
    "mpmath==1.3.0" \
    "pyarrow==26.0.1" \
    "fastparquet==2026.11.0" \
    "fsspec==2026.9.0" \
    "cramjam==2.14.0" \
    "ortools==9.14.6206" \
    "onnxruntime==1.32.0" \
    # Geospatial
    "geopandas==1.0.1" \
    "pyogrio==0.12.1" \
    "pyproj==3.7.2" \
    "shapely==2.1.2" \
    # Visualization & plotting
    "matplotlib==3.10.1" \
    "seaborn==0.13.2" \
    "contourpy==1.3.1" \
    "cycler==0.12.1" \
    "kiwisolver==1.4.9" \
    "fonttools==4.61.1" \
    # Office, PDF, HTML, Markdown & documents
    "openpyxl==3.1.5" \
    "et-xmlfile==2.0.0" \
    "xlrd==2.0.1" \
    "xlsxwriter==3.2.9" \
    "python-docx==1.1.2" \
    "python-pptx==1.0.2" \
    "EbookLib==0.20" \
    "pypdf==7.2.0" \
    "PyPDF2==3.0.1" \
    "pypdfium2==5.15.2" \
    "pdfminer.six==20251230" \
    "pdfplumber==0.11.9" \
    "pdf2image==1.17.1" \
    "reportlab==4.3.1" \
    "fpdf==1.7.2" \
    "fpdf2==2.9.0" \
    "PyLaTeX==1.4.2" \
    "weasyprint==70.0" \
    "beautifulsoup4==4.15.0" \
    "lxml==5.3.1" \
    "html2text==2025.4.15" \
    "Markdown==3.7" \
    "markdown-it-py==4.0.0" \
    "markdownify==1.2.4" \
    "markitdown==0.1.7" \
    "magika==0.6.3" \
    "striprtf==0.0.28" \
    "tabulate==0.9.0" \
    "Jinja2==3.1.6" \
    # Imaging, video, audio, OCR & barcodes
    "pillow==11.1.0" \
    "pillow-heif==1.8.1" \
    "opencv-python==4.11.0.86" \
    "imageio==2.37.0" \
    "imageio-ffmpeg==0.6.0" \
    "moviepy==2.2.1" \
    "pydub==0.25.1" \
    "pytesseract==0.3.13" \
    "pyzbar==0.1.9" \
    # Web, APIs, networking & serialization
    "fastapi==0.139.2" \
    "uvicorn==0.35.0" \
    "starlette==1.10.0" \
    "pydantic==2.13.5" \
    "anyio==4.14.2" \
    "requests==2.32.5" \
    "httpx==0.23.3" \
    "urllib3==2.6.3" \
    "websockets==17.2" \
    "grpcio==1.76.0" \
    "grpcio-tools==1.76.0" \
    "protobuf==6.31.1" \
    "jsonschema==4.23.0" \
    "PyYAML==6.0" \
    "python-dotenv==1.2.4" \
    "python-magic==0.4.27" \
    "rich==14.2.0" \
    "tqdm==4.70.1" \
    "click==8.5.1" \
    "chess==1.11.2" \
    "pytz==2025.2" \
    "tzdata==2025.3" \
    "python-dateutil==2.9.0.post0" \
    "defusedxml==0.7.1"

# ------------------------------------------------------------------------------
# 7. Non-root user & workspace directory (matching UID/GID 1235 `spark`)
# ------------------------------------------------------------------------------
RUN groupadd -g 1235 spark && \
    useradd -m -u 1235 -g 1235 -s /bin/bash spark && \
    mkdir -p /working_dir && \
    chown -R spark:spark /working_dir

USER spark
WORKDIR /working_dir

# Default shell
CMD ["/bin/bash"]
