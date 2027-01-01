# Ruby is installed from precompiled binaries: see https://github.com/jdx/ruby
# When changing RUBY_VERSION, also update both checksums, from the sha256 digests in the release's list of files.
ARG RUBY_VERSION='4.0.10'
ARG RUBY_SHA256_AMD64='d3d209d2369105c59423c838e9c9942e65ebf491ba4a4f8da5dfaea6c2fce5c2'
ARG RUBY_SHA256_ARM64='7fc0d41eeb2224105a9ec6d4376f6e3d0cf84889eb5e65916f3876ccb234e4f2'

# Download Ruby for the platform being built. With --checksum, BuildKit verifies the download and can cache it.
FROM scratch AS ruby-amd64
ARG RUBY_VERSION
ARG RUBY_SHA256_AMD64
ADD --checksum=sha256:${RUBY_SHA256_AMD64} https://github.com/jdx/ruby/releases/download/${RUBY_VERSION}/ruby-${RUBY_VERSION}.x86_64_linux.tar.gz /ruby.tar.gz

FROM scratch AS ruby-arm64
ARG RUBY_VERSION
ARG RUBY_SHA256_ARM64
ADD --checksum=sha256:${RUBY_SHA256_ARM64} https://github.com/jdx/ruby/releases/download/${RUBY_VERSION}/ruby-${RUBY_VERSION}.arm64_linux.tar.gz /ruby.tar.gz

FROM ruby-${TARGETARCH} AS ruby

# prek runs the pre-commit hooks inside the dev container
FROM ghcr.io/j178/prek:0.6.2 AS prek

FROM ubuntu:26.04 AS base

ARG NODE_MAJOR=24
ARG BUNDLER_VERSION='4.0.26'
ARG USER=markus

# Required in order to ensure bind-mounts are owned by the correct user inside the container
# this is NOT required when using docker-desktop since that handles uid mappings differently.
# Set this to the same UID as the user that owns the Markus files on the host machine
# (compose.yaml sets it from the MARKUS_UID environment variable).
ARG UID=1001

# Remove ubuntu user, added in the 23.04 image
RUN userdel -r ubuntu

# Create the user that runs the app
RUN useradd -m -u $UID -s /bin/bash $USER

# Keep downloaded packages, so the apt cache mounts below can reuse them in later builds.
# The steps that run apt mount caches over /var/cache/apt and /var/lib/apt/lists, so the
# downloaded packages and package lists stay out of the image. (Only lists/ is mounted:
# the rest of /var/lib/apt, such as extended_states, belongs in the image.)
RUN rm -f /etc/apt/apt.conf.d/docker-clean && \
    echo 'Binary::apt::APT::Keep-Downloaded-Packages "true";' > /etc/apt/apt.conf.d/keep-cache

# Set up the correct node version AND PostgreSQL repo for later installation
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt/lists,sharing=locked \
    apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get install -yq --no-install-recommends wget ca-certificates sudo gnupg lsb-release && \
    install -m 0755 -d /etc/apt/keyrings && \
    wget --quiet -O - https://www.postgresql.org/media/keys/ACCC4CF8.asc | gpg --dearmor -o /etc/apt/keyrings/postgresql.gpg && \
    echo "deb [signed-by=/etc/apt/keyrings/postgresql.gpg] http://apt.postgresql.org/pub/repos/apt $(lsb_release -cs)-pgdg main" > /etc/apt/sources.list.d/pgdg.list && \
    wget -O /tmp/setup_node.sh https://deb.nodesource.com/setup_$NODE_MAJOR.x && \
    sh /tmp/setup_node.sh && \
    rm /tmp/setup_node.sh

# Copy the debian package containing system dependencies
COPY markus_2.11.0_all.deb /

# Install basic system dependencies and the specific PG client version
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt/lists,sharing=locked \
    apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get install -yq --no-install-recommends \
    /markus_2.11.0_all.deb \
    postgresql-client-18 && \
    rm /markus_2.11.0_all.deb

# Install Ruby from the tarball downloaded by the ruby stage above. The tarball is bind-mounted, so it is not saved in the image.
RUN --mount=type=bind,from=ruby,source=/ruby.tar.gz,target=/tmp/ruby.tar.gz \
    tar --strip-components=1 -C /usr/local -xzf /tmp/ruby.tar.gz

## This ssh setup is so that if git over ssh is enabled later on, by installing the openssh-server package (or similar)
## Then everything will just work out of the box

# Setup ssh configuration
RUN mkdir -p /home/${USER}/.ssh && \
    chmod 700 /home/${USER}/.ssh && \
    chown "${USER}:${USER}" /home/${USER}/.ssh

# Make temporary dir for ssh server (should not be necessary)
RUN mkdir -p -m0755 /var/run/sshd

# Add scripts used by git-over-ssh
RUN ln -s /app/lib/repo/markus-git-shell.sh /usr/local/bin/markus-git-shell.sh
COPY ./lib/repo/authorized_key_command.sh /usr/local/bin/authorized_key_command.sh

# Update the sshd configuration to restrict access by the $USER user
# NOTE: This block can follow "Match User #{USER}" if using openssh version 8.4+ (ubuntu 22.04+)
#       in order to make these settings specific to the $USER user. (The Match User
#       syntax is not supported in Included files prior to this version).
RUN mkdir -p /etc/ssh/sshd_config.d/ && printf "PermitRootLogin no\n\
AuthorizedKeysFile none\n\
AuthorizedKeysCommand /usr/local/bin/authorized_key_command.sh %%h\n\
AuthorizedKeysCommandUser ${USER}\n"\
> /etc/ssh/sshd_config.d/markus.conf

WORKDIR /app

FROM base AS dev

ARG USER
ARG BUNDLER_VERSION

# Set GEM_HOME so that gems are installed in the /bundle directory
ENV GEM_HOME="/bundle"

# Set PATH so that executables provided by gems are available on the PATH
ENV PATH="$GEM_HOME/bin:$GEM_HOME/gems/bin:$PATH"

# install optional system dependencies, and command-line tools for development (gh comes from GitHub's package repository)
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt/lists,sharing=locked \
    apt-get update -qq && \
    DEBIAN_FRONTEND=noninteractive apt-get -y install software-properties-common && \
    DEBIAN_FRONTEND=noninteractive add-apt-repository -y ppa:deadsnakes/ppa && \
    wget --quiet -O /etc/apt/keyrings/githubcli.gpg https://cli.github.com/packages/githubcli-archive-keyring.gpg && \
    chmod go+r /etc/apt/keyrings/githubcli.gpg && \
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli.gpg] https://cli.github.com/packages stable main" > /etc/apt/sources.list.d/github-cli.list && \
    apt-get update -qq && \
    DEBIAN_FRONTEND=noninteractive apt-get install -yq --no-install-recommends openssh-server \
                                                                               python3.13 \
                                                                               python3.13-dev \
                                                                               python3.13-venv \
                                                                               equivs \
                                                                               libjemalloc2 \
                                                                               gh \
                                                                               less \
                                                                               vim-tiny

COPY --from=prek /prek /usr/local/bin/prek

# pre-create mount-points for volumes and set ownership of these mountpoints
RUN mkdir -p /bundle \
             /app/data/development \
             /app/data/development/repos \
             /app/tmp \
             /app/node_modules \
             /app/log \
             /app/venv \
             /jekyll \
             /home/${USER}/.config/gh \
             /home/${USER}/.vscode-server/data/Machine && \
             chown -R ${USER}:${USER} /bundle /app /jekyll /home/${USER}/.config /home/${USER}/.vscode-server

USER $USER

# install bundler
RUN gem install bundler -v $BUNDLER_VERSION && bundle config set --local without 'unicorn'

# symlink files for git-over-ssh
RUN ln -s /app/.dockerfiles/git-ssh.rc /home/${USER}/.ssh/rc && \
    ln -s /app/.dockerfiles/ssh.pg_service.conf /home/${USER}/.pg_service.conf

FROM base AS prod

ARG USER
ARG BUNDLER_VERSION

# pre-create mount-points for volumes and set ownership of these mountpoints
RUN mkdir -p /app/public /app/log /app/data/production/repos && chown -R ${USER}:${USER} /app

# Copy over all app files
COPY --chown=${USER}:${USER} . /app
COPY --chown=${USER}:${USER} .dockerfiles/database.yml.postgresql /app/config/database.yml
COPY --chown=${USER}:${USER} .dockerfiles/git-ssh.rc /home/${USER}/.ssh/rc

# Install bundler
# (deployment is saved to the config so that later bundle commands, including in containers, find the installed gems)
RUN gem install bundler -v $BUNDLER_VERSION && \
    bundle config set --local without 'development test offline production_test telemetry' && \
    bundle config set --local deployment true

USER $USER

# Ensure that the $USER is referenced in .ssh/rc
RUN sed "s:/markus/:/${USER}/:g" /home/${USER}/.ssh/rc

ENV RAILS_ENV=production
ENV NODE_ENV=production

# Install gems
RUN SECRET_KEY_BASE=1 bundle install

# Precompile assets
RUN SECRET_KEY_BASE=1 NO_SCHEMA_VALIDATE=true NO_INIT_SCHEDULER=true PGDATABASE=dummy bundle exec rails assets:precompile
