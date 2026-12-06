# ---------------------------------------------------------------------------
# All app-specific values (app name, version, bundle ID, signing identity,
# notary team ID, ...) live in Scripts/config.sh. Edit that one file to
# retarget this Makefile + Scripts/ folder at a different app, or override
# any value from the environment / make command line, e.g.:
#   APP_NAME=OtherApp VERSION=0.1.0 make dmg
# ---------------------------------------------------------------------------
CONFIG_SH := Scripts/config.sh

APP_NAME      ?= $(shell bash -c '. ./$(CONFIG_SH) >/dev/null 2>&1; echo "$${APP_NAME:-app}"')
APP_NAME_SAFE ?= $(shell bash -c '. ./$(CONFIG_SH) >/dev/null 2>&1; echo "$${APP_NAME_SAFE:-app}"')
VERSION       ?= $(shell bash -c '. ./$(CONFIG_SH) >/dev/null 2>&1; echo "$${APP_VERSION:-0.0.0}"')

# Developer ID identity used for real (notarizable) release builds.
SIGNING_IDENTITY ?= $(shell bash -c '. ./$(CONFIG_SH) >/dev/null 2>&1; echo "$$SIGNING_IDENTITY_DEFAULT"')

.PHONY: all build dmg notarize release run clean icons

all: dmg

icons:
	bash Scripts/generate_icons.sh

build:
	bash Scripts/build_app.sh

dmg: build
	bash Scripts/package_dmg.sh

# Full release path: build + package with the Developer ID identity, then submit
# to Apple's notary service and staple the resulting ticket to the DMG.
# Notary credentials come from NOTARY_APPLE_ID / NOTARY_APP_PASSWORD /
# NOTARY_TEAM_ID, or a stored keychain profile (name: NOTARY_KEYCHAIN_PROFILE
# in Scripts/config.sh, default "notarize").
notarize:
	SIGNING_IDENTITY="$(SIGNING_IDENTITY)" $(MAKE) dmg
	bash Scripts/notarize_dmg.sh

# Publish the notarized build/$(APP_NAME).dmg to a GitHub release. Run AFTER
# 'make notarize'. Version comes from Scripts/config.sh unless overridden
# (VERSION=x.y.z make release); optional release notes: NOTES="..." make release.
release:
	@test -f build/$(APP_NAME).dmg || { echo "❌ build/$(APP_NAME).dmg not found — run 'make notarize' first."; exit 1; }
	@echo "🔎 Validating stapled notarization ticket..."
	xcrun stapler validate build/$(APP_NAME).dmg
	@echo "🚀 Creating GitHub release v$(VERSION)..."
	gh release create v$(VERSION) build/$(APP_NAME).dmg --title "$(APP_NAME) $(VERSION)" $(if $(NOTES),--notes "$(NOTES)")
	@echo "✅ Release v$(VERSION) published with build/$(APP_NAME).dmg"

run: build
	open build/$(APP_NAME).app

clean:
	rm -rf build /tmp/$(APP_NAME_SAFE)* /tmp/clang-cache
