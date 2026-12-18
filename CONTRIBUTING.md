# Contributing to Slotnr

Thanks for your interest in Slotnr! This project welcomes bug reports, feature requests, and pull requests from everyone. This guide explains how to set up the project and the conventions we use, so contributions fit the existing structure.

By participating in this project, you agree to abide by the [Code of Conduct](CODE_OF_CONDUCT.md), and your contributions will be licensed under GPLv3, the same as the rest of the project.

## Reporting issues and requesting features

- Use [GitHub Issues](https://github.com/suriyaprakhash/slotnr/issues) for bugs and feature requests — the templates guide you through the information a fix needs.
- Before filing, check whether the issue already exists.
- For anything else (questions, support), email [contact@suriyaprakhash.com](mailto:contact@suriyaprakhash.com?subject=Slotnr).

## Setting up local development

Requirements:

- macOS 13 or later
- Xcode command line tools (`xcode-select --install`)

```bash
git clone https://github.com/suriyaprakhash/slotnr.git
cd slotnr

make build     # Build build/Slotnr.app
make run       # Build and launch build/Slotnr.app
make reg-test  # Run the test suite (swift test -j 1)
make dmg       # Build the app and create an ad-hoc-signed build/Slotnr.dmg
make clean     # Remove build/ and the temporary DMG staging directory
```

Local development builds are ad-hoc signed, so macOS may treat each new build as a different Accessibility identity and ask for permission again. That is expected during development.

Note: `make reg-test` needs the full Xcode toolchain. If `xcode-select` points at the Command Line Tools, the tests fail with a `TestingMacros` plugin error; fix it with `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`.

### Project layout

- `Sources/Slotnr/Managers/` — accessibility, desktop/Spaces discovery, window positioning, saved layouts, and shortcuts.
- `Sources/Slotnr/Models/` — snap zones, layout models, settings, and window history.
- `Sources/Slotnr/UI/` — dashboard, menu bar, snap controls, and HUD.
- `Tests/SlotnrTests/` — unit tests.
- `Resources/` — app metadata, entitlements, and the DMG installation note.
- `Scripts/` + `Makefile` — build, packaging, notarization, and release tooling.
- `web/` — the static website (deployed to GitHub Pages).
- `Scripts/config.sh` — single source of truth for app-specific values (name, version, bundle ID, signing).

## Creating a branch

Branch off an up-to-date `main` and use kebab-case names:

- `feature/<what-you-are-adding>` — e.g. `feature/quick-snap-preview`
- `fix/<what-you-are-fixing>` — e.g. `fix/small-icons`
- `docs/<what-you-are-updating>` — documentation-only changes
- `web/<what-you-are-changing>` — website-only changes

## Commit conventions

- One-line subject, starting lowercase, no trailing period.
- Keep it under 72 characters and make it describe what the change does.
- One logical change per commit; keep commits small.
- An optional body is fine when the *why* is not obvious.
- No type prefixes are used (this project does not use Conventional Commits).

Examples from this repository's history:

```
added sparkle for auto update tracking
fixed small icons
disabled snapping app win on a diff desktop space
```

## Creating a pull request

1. Make sure `make build` and `make reg-test` both pass.
2. Push your branch and open a pull request targeting `main`.
3. Title the PR after the branch: `Feature/<kebab-case>`, `Fix/<kebab-case>`, `Docs/<kebab-case>`, or `Web/<kebab-case>` (first word capitalized).
4. Fill in the PR template and link the issue with `Closes #N`.
5. Keep PRs small and focused — one feature or one fix per PR.
6. The maintainer verifies the build and tests, then merges via GitHub's **merge commit** into `main` (no squash or rebase).
7. Do not bump `APP_VERSION` or `APP_BUILD_NUMBER` in `Scripts/config.sh` — release versioning is a maintainer action, see [Publishing a release](README.md#publishing-a-release).

## Testing

- The test suite lives in `Tests/SlotnrTests/` and runs with `make reg-test`.
- `make reg-test` runs `swift test -j 1` — the serial flag is required, because parallel Swift builds race in the TestingMacros plugin.
- Add tests for new logic (snap zone geometry, persistence, settings, and the like).

## Website changes

- The site is plain HTML/CSS in `web/`, deployed to the `gh-pages` branch by GitHub Actions.
- Design values come from the tokens in [`DESIGN.md`](DESIGN.md) (colors, typography, spacing, components) — use them instead of inventing new ones.
- Check both the light and dark appearances.
- If the UI visibly changes, refresh the screenshots in `web/assets/`.

## Labels and milestones

Issues are triaged with a single primary label plus optional qualifiers:

| Label | Meaning |
| --- | --- |
| `bug` | Something that should work doesn't |
| `enhancement` | New or improved behavior |
| `documentation` | A docs or README fix or clarification |
| `accessibility` | macOS Accessibility permission behavior |
| `question` | Needs discussion or more information |
| `good first issue` | Small, self-contained, good for a first contribution |
| `help wanted` | Actively looking for a contributor |
| `duplicate` / `invalid` / `wontfix` | Closed issue categories |

Milestones track where work lands. Pick by the scope of the change, not a fixed version number:

| Milestone bucket | What goes in |
| --- | --- |
| Next minor version | Bug fixes and small enhancements |
| Following minor version | Larger features |
| Major version (`x.0.0-rc.x` naming) | Breaking changes and major redesigns |

## Releases

Releases are handled by the maintainer. See [Publishing a release](README.md#publishing-a-release) in the README. Contributors should not touch the version values in `Scripts/config.sh`.
