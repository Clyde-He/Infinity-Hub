# Release

Infinity Hub is distributed outside the Mac App Store with Developer ID signing, Hardened Runtime, Apple notarization, and GitHub Releases.

## Prerequisites

- The `Infinity Hub` scheme is shared and committed.
- `MARKETING_VERSION` contains the user-facing version.
- `CURRENT_PROJECT_VERSION` contains a globally increasing build number.
- `.github/release-notes.md` describes the user-visible changes.
- `APPLE_TEAM_ID` and the release secrets are configured in GitHub.
- The release commit is on `main` and ready to tag.

## Publish

Create and push a tag that exactly matches the Xcode versions:

```bash
git tag vX.Y.Z-build.N
git push origin vX.Y.Z-build.N
```

The workflow rejects mismatched tags. A successful run archives Infinity Hub, signs it with Developer ID, submits it to Apple's notary service, staples the ticket, validates it with Gatekeeper, and uploads the notarized ZIP plus a SHA-256 checksum.

## Retry

Use the Release workflow's manual dispatch with the existing tag. A successful retry replaces the existing assets without creating a second tag.

## Sparkle Updates

Infinity Hub checks `https://updates.specos.design/infinityhub/appcast.xml` for updates of itself. Automatic checks are on by default, and Release builds also offer **Check for Updates…** in the menu bar panel's gear menu. The shared `specos-update` R2 bucket serves `updates.specos.design`, and the release workflow adds each notarized ZIP to that feed, so installed copies keep updating after older GitHub Releases are deleted.

Configure or replace the Sparkle and R2 secrets from a Specos Workflows checkout:

```sh
./scripts/configure-sparkle-secrets.sh Clyde-He/Infinity-Hub \
  --bundle-id design.specos.infinityhub
```

It writes `SPARKLE_PRIVATE_KEY`, `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, and `R2_SECRET_ACCESS_KEY`, and prints the public key that belongs in `SUPublicEDKey` in `Infinity Hub/Info.plist`. The private key lives in the login Keychain under the account `design.specos.infinityhub`; keep a backup in a password manager. Losing it strands every installed copy on its current version.

Sparkle compares build numbers, so every release, including a build-only release, needs a strictly higher `CURRENT_PROJECT_VERSION` than the last published one. Installed copies never offer a release whose build number is not higher.

`.github/release-notes.md` also becomes the description in Infinity Hub's update window, with its `## Installation` section removed, so write it for people updating from inside the app as well as for the GitHub Release.
