# iac-runner

The GitHub Actions runner image of [ovsds/iac](https://github.com/ovsds/iac)'s self-hosted runners, built here on
free GitHub-hosted runners as the repository is public, and published as the public `ghcr.io/ovsds/iac-runner`.

- `Dockerfile` and `.github/workflows/build.yaml` are edited here, through PRs to `main`.
- iac pins the `main` commit it builds from and pushes a branch on top of it holding its pins in `pins/` - the mise
  config and lock files, the device flakes' `flake.nix` and `flake.lock`, the OpenTofu lock files and
  `setup_environment`'s action - and the image's `TAG`, a hash of those pins and the commit. `pins/` is the build
  context.
- A `pr/<N>` branch, from an iac PR changing the pins or the pinned commit, only builds. An `image/<tag>` branch, from
  iac's Deploy, also pushes the tag when ghcr lacks it.
- A change here reaches the runners once iac pins its commit: that iac PR builds it, and its Deploy publishes it.
- The `FROM` image follows the `actions-runner` pin of iac's `arc_scale_set` module; bump both together.
