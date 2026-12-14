# CI automation (pending workflow scope)

The intended workflow is `.github/workflows/update-repo.yml`: on manual
dispatch (input: version) or on push of a new APK under `repo/`, it
installs fdroidserver + JDK + apksigner, runs `scripts/add-release.sh`,
and commits the regenerated index. GitHub Pages then serves the result.

It is not pushed yet: the maintainer `gh` token lacks the `workflow`
scope, so GitHub rejects workflow-file pushes. Once the scope is granted
(`gh auth refresh -s workflow`), push the workflow below as-is.

Secrets already configured on this repo:

- `FDROID_KEYSTORE_BASE64`, `FDROID_KEYSTORE_PASSWORD`, `FDROID_KEY_ALIAS`
  — repository index signing key.
- `VPNSMGR_RELEASE_TOKEN` — still needed for CI to download APKs from
  the private `trueopenseat/vpnsmgr-rs` releases (read-only token).

```yaml
name: Update F-Droid repo
on:
  workflow_dispatch:
    inputs:
      version:
        description: vpnsmgr-rs release version, e.g. 0.1.3
        required: true
permissions:
  contents: write
jobs:
  update:
    runs-on: ubuntu-24.04
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: '21'
      - name: Install fdroidserver and apksigner
        run: |
          pip install fdroidserver
          sudo apt-get update && sudo apt-get install -y apksigner
      - name: Add release and regenerate index
        env:
          GH_TOKEN: ${{ secrets.VPNSMGR_RELEASE_TOKEN }}
          FDROID_KEYSTORE_BASE64: ${{ secrets.FDROID_KEYSTORE_BASE64 }}
          FDROID_KEYSTORE_PASSWORD: ${{ secrets.FDROID_KEYSTORE_PASSWORD }}
          FDROID_KEY_ALIAS: ${{ secrets.FDROID_KEY_ALIAS }}
        run: scripts/add-release.sh "${{ inputs.version }}"
      - name: Commit index
        run: |
          git config user.name "github-actions[bot]"
          git config user.email "github-actions[bot]@users.noreply.github.com"
          git add repo metadata
          git commit -m "Add vpnsmgr ${{ inputs.version }}" || echo "no changes"
          git push
```
