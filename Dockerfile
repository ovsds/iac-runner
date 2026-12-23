# syntax=docker/dockerfile:1.10

# README.md names the pins this reads and the base image's pin
FROM ghcr.io/actions/actions-runner:2.339.1@sha256:c42d2486c3e48af611257202bf1616cceaa916d5b56d5a1c84a5a138d206e84f

SHELL ["/bin/bash", "-euo", "pipefail", "-c"]

ENV PATH="/home/runner/.nix-profile/bin:/home/runner/.local/share/mise/bin:${PATH}" \
    NIX_PROFILES="/nix/var/nix/profiles/default /home/runner/.nix-profile" \
    NIX_SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt

# The pins are only bind-mounted, so only the flake files reach a layer, through the store; the GitHub token is a
# secret mount for the steps GitHub's API rate limits would otherwise throttle.

# mise at setup_environment's version, where mise-action finds it and verifies it instead of downloading one
RUN --mount=type=bind,target=/tmp/context \
    version="$(sed -n '/mise-version:/,/default:/s/^ *default: *"\(.*\)"$/\1/p' \
      /tmp/context/.github/actions/setup_environment/action.yaml)"; \
    asset="mise-v${version}-linux-x64"; \
    dir=/home/runner/.local/share/mise/bin; \
    mkdir -p "${dir}"; \
    curl -fsSL -o "${dir}/mise" "https://github.com/jdx/mise/releases/download/v${version}/${asset}"; \
    curl -fsSL "https://github.com/jdx/mise/releases/download/v${version}/SHASUMS256.txt" \
      | sed -n "s|  ./${asset}\$|  ${dir}/mise|p" | sha256sum --check --strict; \
    chmod +x "${dir}/mise"; \
    printf '%s' "${version}" >"${dir}/mise-version"

# --locked, as mise-action passes it when the repository has a lock file
RUN --mount=type=bind,target=/tmp/context \
    --mount=type=secret,id=github_token,env=GITHUB_TOKEN,uid=1001 \
    cd /tmp/context; \
    MISE_TRUSTED_CONFIG_PATHS=/tmp/context MISE_ENV=ci mise install --locked; \
    rm -rf /home/runner/.cache

# Single-user Nix through install-nix-action's own script at setup_environment's pin, so the version and nix.conf
# match a job's, without a token in nix.conf; on this image the action then exits, as nix is on PATH. The installer
# needs xz, which the base image lacks and mise.toml provides.
RUN --mount=type=bind,target=/tmp/context \
    sha="$(sed -n 's|.*cachix/install-nix-action@\([0-9a-f]\{40\}\).*|\1|p' \
      /tmp/context/.github/actions/setup_environment/action.yaml)"; \
    curl -fsSL -o /tmp/install-nix.sh \
      "https://raw.githubusercontent.com/cachix/install-nix-action/${sha}/install-nix.sh"; \
    cd /tmp/context; \
    USER=runner RUNNER_TEMP=/tmp GITHUB_ENV=/dev/null GITHUB_PATH=/dev/null \
      INPUT_ENABLE_KVM=false INPUT_SET_AS_TRUSTED_USER=true INPUT_EXTRA_NIX_CONFIG= INPUT_INSTALL_OPTIONS= \
      INPUT_INSTALL_URL= INPUT_NIX_PATH= MISE_TRUSTED_CONFIG_PATHS=/tmp/context MISE_LOCKED=true \
      mise exec conda:xz-tools -- bash /tmp/install-nix.sh; \
    rm /tmp/install-nix.sh; \
    nix --version

# Each flake from its flake.nix and flake.lock alone, as the device flakes read devices/shared, which pins/ does not
# hold; nixos-rebuild-ng is the one Deploy runs from oracle-vm's nixpkgs
RUN --mount=type=bind,target=/tmp/context \
    --mount=type=secret,id=github_token,env=GITHUB_TOKEN,uid=1001 \
    if [[ -n "${GITHUB_TOKEN:-}" ]]; then export NIX_CONFIG="access-tokens = github.com=${GITHUB_TOKEN}"; fi; \
    for flake in /tmp/context/devices/*/flake.nix; do \
      device="$(basename "$(dirname "${flake}")")"; \
      mkdir -p "/tmp/flakes/${device}"; \
      cp "${flake}" "$(dirname "${flake}")/flake.lock" "/tmp/flakes/${device}/"; \
      nix flake archive "/tmp/flakes/${device}"; \
      nix build --no-link "/tmp/flakes/${device}#formatter.x86_64-linux"; \
    done; \
    nix build --no-link --inputs-from /tmp/flakes/oracle-vm nixpkgs#nixos-rebuild-ng; \
    rm -rf /tmp/flakes /home/runner/.cache

# One stub module per lock file, requiring its providers at the locked versions, as OpenTofu caches only providers a
# lock file names
RUN --mount=type=bind,target=/tmp/context \
    export TF_CLI_CONFIG_FILE=/tmp/context/infra/tofu.tfrc; \
    mkdir -p /home/runner/.terraform.d/plugin-cache; \
    cd /tmp/context; \
    while IFS= read -r lock; do \
      stub="$(mktemp -d)"; \
      cp "${lock}" "${stub}/.terraform.lock.hcl"; \
      awk ' \
        BEGIN { print "terraform {\n  required_providers {" } \
        /^provider "/ { gsub(/"/, "", $2); source = $2 } \
        /^  version / { gsub(/"/, "", $3); printf "    p%d = {\n      source  = \"%s\"\n      version = \"%s\"\n    }\n", n++, source, $3 } \
        END { print "  }\n}" }' "${lock}" >"${stub}/main.tf"; \
      MISE_TRUSTED_CONFIG_PATHS=/tmp/context MISE_LOCKED=true mise exec -- tofu -chdir="${stub}" init -backend=false -input=false >/dev/null; \
      rm -rf "${stub}"; \
    done < <(find . -name .terraform.lock.hcl); \
    rm -rf /home/runner/.cache

# Node at mise.toml's version in the runner's default tool cache, where actions/setup-node finds it
RUN --mount=type=bind,target=/tmp/context \
    version="$(sed -n 's/^node = "\(.*\)"$/\1/p' /tmp/context/mise.toml)"; \
    asset="node-v${version}-linux-x64.tar.gz"; \
    dir="/home/runner/_work/_tool/node/${version}"; \
    mkdir -p "${dir}/x64"; \
    curl -fsSL -o "/tmp/${asset}" "https://nodejs.org/dist/v${version}/${asset}"; \
    curl -fsSL "https://nodejs.org/dist/v${version}/SHASUMS256.txt" \
      | sed -n "s|  ${asset}\$|  /tmp/${asset}|p" | sha256sum --check --strict; \
    tar -xzf "/tmp/${asset}" -C "${dir}/x64" --strip-components=1; \
    rm "/tmp/${asset}"; \
    touch "${dir}/x64.complete"
