# iac-runner

The GitHub Actions runner image of [ovsds/iac](https://github.com/ovsds/iac)'s self-hosted runners, built here on
free GitHub-hosted runners as the repository is public, and published as `ghcr.io/ovsds/iac-runner`, a public package so runners pull it without a secret.

- `pins/` is a copy of iac's tool pins at their iac paths and the build context; only the flake files land in the image.
- When iac's pins change, a PR here copies them; until it merges, iac's jobs download the difference at runtime.
- Each merge to `main` publishes `ghcr.io/ovsds/iac-runner:<commit>`; iac's runners use the tag iac pins.
- The `FROM` image follows the `actions-runner` pin of iac's `arc_scale_set` module; bump both together.
