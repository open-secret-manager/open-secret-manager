# Arch Linux (AUR) packaging templates

> **Status:** Community AUR `PKGBUILD` and `.SRCINFO` templates verified in an
> `archlinux:latest` container (`makepkg` + `namcap`). As documented in
> [`docs/release.md`](../../docs/release.md), Linux packages have not yet been
> verified interactively on a physical Arch Linux desktop session (see issue
> `#61`).

## Packages

- [`open-secret-manager-bin/`](open-secret-manager-bin/) — Repackages the
  official signed GitHub Release Linux `amd64` `.deb` archive
  (`Open-Secret-Manager-<version>-linux-amd64.deb`), installing
  `open-secret-manager`, `osm-native-host`, desktop entry, and icons. Fastest
  install for `x86_64` users.
- [`open-secret-manager/`](open-secret-manager/) — Builds `open-secret-manager`
  and `osm-native-host` from the signed `desktop-v<version>` source tarball
  using locked Cargo (`--frozen`) and npm (`npm ci`) dependency graphs. Supports
  both `x86_64` and `aarch64`.

## Verifying a release before pushing to AUR

Before updating `pkgver` / `sha256sums` and pushing to the AUR, verify the
GitHub Release artifacts following [`docs/release.md`](../../docs/release.md):

1. **Download the release assets** for `desktop-v<version>` into a temporary
   directory (`release-dir/`):
   ```sh
   gh release download "desktop-v<version>" --repo open-secret-manager/open-secret-manager --dir release-dir
   ```
2. **Verify SHA-256 sums:**
   ```sh
   (cd release-dir && sha256sum -c --ignore-missing SHA256SUMS)
   ```
3. **Verify GitHub OIDC Sigstore SLSA v1 provenance:**
   ```sh
   gh attestation verify "release-dir/Open-Secret-Manager-<version>-linux-amd64.deb" \
     --bundle "release-dir/Open-Secret-Manager-<version>-linux-amd64.deb.sigstore.json" \
     --repo open-secret-manager/open-secret-manager
   ```
4. **Verify the full 2-of-2 release manifest** (offline hybrid
   `Ed25519 + FIPS 204 ML-DSA-65` maintainer signature AND Sigstore SLSA
   provenance):
   ```sh
   scripts/sign-release-manifest.sh verify-desktop \
     --current 0.0.0 \
     --target linux-amd64 \
     --dir release-dir
   ```
5. **For source builds (`open-secret-manager`), verify the signed Git tag**
   against the maintainer's published SSH signing key before recording the
   source tarball SHA-256:
   ```sh
   git fetch --tags origin
   git tag -v "desktop-v<version>"
   ```

## Updating `.SRCINFO` and validating locally

From either package directory on Arch Linux (or inside an `archlinux` container
running as a non-root build user):

```sh
# Regenerate .SRCINFO after any PKGBUILD edit
makepkg --printsrcinfo > .SRCINFO

# Build and lint the package
makepkg -s --noconfirm
namcap PKGBUILD open-secret-manager*.pkg.tar.zst
```

When bumping a desktop release from this repository, pass the Linux `.deb`
SHA-256 (and optional source tarball SHA-256) to
`scripts/update-package-manifests.sh` to keep Homebrew, WinGet, and AUR
checksums aligned.
