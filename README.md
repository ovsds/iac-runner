# iac-runner

The GitHub Actions runner image of [ovsds/iac](https://github.com/ovsds/iac)'s self-hosted runners, built here on
free GitHub-hosted runners as the repository is public, and published as `ghcr.io/ovsds/iac-runner`, a public package so runners pull it without a secret.

- `pins/` is a copy of iac's tool pins at their iac paths and the build context; only the flake files land in the image.
- When iac's pins change, a PR here copies them; until it merges, iac's jobs download the difference at runtime.
- Each merge to `main` publishes `ghcr.io/ovsds/iac-runner:<commit>`, and its `publish` job summary names the pushed
  `<commit>@sha256:<digest>`, the reference iac's runners pin.
- The `FROM` image is pinned as `<tag>@sha256:<digest>` and follows the `actions-runner` pin of iac's `arc_scale_set`
  module; bump both together, tag and digest.
