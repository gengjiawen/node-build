FROM ubuntu:26.04

ENV DEBIAN_FRONTEND=noninteractive

ENV LC_ALL en_US.UTF-8
ENV LANG en_US.UTF-8
ENV LANGUAGE en_US.UTF-8
ENV TZ=Asia/Singapore

RUN apt update && \
    apt install -y \
        build-essential \
        software-properties-common \
        git \
        git-lfs \
        curl \
        ca-certificates \
        wget \
        gnupg \
        ssh \
        tar \
        rsync \
        bubblewrap \
        ccache \
        clang \
        clangd \
        clang-format \
        clang-tidy \
        clang-tools \
        llvm \
        lldb \
        gdb \
        strace \
        file \
        ninja-build \
        locales \
        locales-all \
        python3 \
        python3-pip \
        python-is-python3 \
        pkg-config \
        libssl-dev \
        iproute2 \
        iputils-ping \
        traceroute \
        dnsutils \
        psmisc \
        graphviz \
        jq \
        sudo \
        time \
        ffmpeg \
        vim \
        tmux \
        default-jdk \
        libopengl0 \
        libxcb-cursor0

# tzdata defaults /etc/localtime to UTC; set it too so SSH sessions, which don't inherit ENV, match TZ
RUN ln -snf /usr/share/zoneinfo/$TZ /etc/localtime && echo $TZ > /etc/timezone

# Configure Git LFS at the system level before switching users
RUN git lfs install --system

# add homebrew
RUN useradd -l -u 33333 -G sudo -md /home/gitpod -s /bin/bash -p gitpod gitpod \
    # passwordless sudo for users in the 'sudo' group
    && sed -i.bkp -e 's/%sudo\s\+ALL=(ALL\(:ALL\)\?)\s\+ALL/%sudo ALL=NOPASSWD:ALL/g' /etc/sudoers

USER gitpod

RUN mkdir -p ~/.cache && /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"


ENV PATH=/home/linuxbrew/.linuxbrew/bin:/home/linuxbrew/.linuxbrew/sbin/:$PATH
ENV MANPATH="$MANPATH:/home/linuxbrew/.linuxbrew/share/man" \
    INFOPATH="$INFOPATH:/home/linuxbrew/.linuxbrew/share/info" \
    HOMEBREW_NO_AUTO_UPDATE=1

# add homebrew end

RUN brew install git gh glab fish n sqlite3 curl cmake go sevenzip ripgrep mihomo meow

USER root
ENV PATH=/usr/lib/ccache:$PATH
# Install fkill via system npm so every user can access it from /usr/local/bin.
RUN n lts && npm i -g n yarn pnpm npm@11 fkill-cli
RUN ln -sfn "$(which 7zz)" /usr/local/bin/7z \
    && ln -sfn /home/linuxbrew/.linuxbrew/bin/mihomo /usr/local/bin/mihomo \
    && ln -sfn /home/linuxbrew/.linuxbrew/bin/meow /usr/local/bin/meow \
    && ln -sfn /home/linuxbrew/.linuxbrew/bin/meow-cli /usr/local/bin/meow-cli

# install google chrome
RUN apt-get update \
  && apt-get install -y apt-transport-https \
  && curl -fsSL https://dl.google.com/linux/linux_signing_key.pub | gpg --dearmor -o /usr/share/keyrings/google-chrome-keyring.gpg \
  && echo "deb [arch=amd64 signed-by=/usr/share/keyrings/google-chrome-keyring.gpg] https://dl.google.com/linux/chrome/deb/ stable main" > /etc/apt/sources.list.d/google-chrome.list \
  && apt-get update && apt-get install -y google-chrome-stable --no-install-recommends \
  && apt-get install -y fonts-noto fonts-noto-cjk

# playwright system deps for chromium/chrome only (also pulls xvfb + test fonts)
RUN npx -y playwright@latest install-deps chromium

RUN pip3 install scons setuptools --break-system-packages

USER gitpod
ENV PNPM_HOME=/home/gitpod/.pnpm
ENV PATH="${PATH}:${PNPM_HOME}:${PNPM_HOME}/bin"
RUN pnpm config set -g update-notifier false
RUN pnpm i -g node-gyp @gengjiawen/node-dev envinfo npm-check-updates @openai/codex @anthropic-ai/claude-code @getpaseo/cli

RUN pnpx @gengjiawen/os-init set-fish

# setup lldb script for debug v8
RUN node-dev setuplldb

USER gitpod
ENV RUSTUP_HOME=/home/gitpod/.rustup
ENV CARGO_HOME=/home/gitpod/.cargo
ENV PATH=$CARGO_HOME/bin:$PATH

RUN mkdir -p "$CARGO_HOME" "$RUSTUP_HOME" \
  && curl -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain stable -c rust-analyzer -c rust-src -c rustfmt -c clippy

RUN cargo install --git https://github.com/rustwasm/wasm-pack && rustup target add wasm32-unknown-unknown && cargo install cargo-workspaces cargo-insta

USER root
RUN echo 'export PATH=/home/gitpod/.jsvu/bin:/home/gitpod/.local/bin:/home/linuxbrew/.linuxbrew/bin:/home/linuxbrew/.linuxbrew/sbin/:/home/gitpod/.pnpm:/home/gitpod/.pnpm/bin:/home/gitpod/.cargo/bin:/home/gitpod/.yarn/bin:$PATH' >> /home/gitpod/.bashrc
RUN bash -lc "echo -e 'export RUSTUP_HOME=/home/gitpod/.rustup\nexport CARGO_HOME=/home/gitpod/.cargo\nexport PNPM_HOME=/home/gitpod/.pnpm\nexport pnpm_config_minimum_release_age=0' >> /home/gitpod/.bashrc"
RUN echo 'export PATH=/home/gitpod/.jsvu/bin:/home/gitpod/.local/bin:/home/linuxbrew/.linuxbrew/bin:/home/linuxbrew/.linuxbrew/sbin/:/home/gitpod/.pnpm:/home/gitpod/.pnpm/bin:/home/gitpod/.cargo/bin:/home/gitpod/.yarn/bin:$PATH' >> /root/.bashrc
RUN bash -lc "echo -e 'export RUSTUP_HOME=/home/gitpod/.rustup\nexport CARGO_HOME=/home/gitpod/.cargo\nexport PNPM_HOME=/home/gitpod/.pnpm\nexport pnpm_config_minimum_release_age=0' >> /root/.bashrc"
