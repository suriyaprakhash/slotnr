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
APP_BUILD_NUMBER ?= $(shell bash -c '. ./$(CONFIG_SH) >/dev/null 2>&1; echo "$${APP_BUILD_NUMBER:-1}"')

# Developer ID identity used for real (notarizable) release builds.
SIGNING_IDENTITY ?= $(shell bash -c '. ./$(CONFIG_SH) >/dev/null 2>&1; echo "$$SIGNING_IDENTITY_DEFAULT"')

.PHONY: all build reg-test dmg notarize release sparkle-keys run clean icons

all: dmg

icons:
	bash Scripts/generate_icons.sh

build:
	APP_VERSION="$(VERSION)" APP_BUILD_NUMBER="$(APP_BUILD_NUMBER)" bash Scripts/build_app.sh

# Run the local regression test suite (no CI). Serial (-j 1) to avoid a
# TestingMacros plugin race in parallel Swift builds.
reg-test:
	swift test -j 1

dmg: build
	bash Scripts/package_dmg.sh

# Full release path: build + package with the Developer ID identity, then submit
# to Apple's notary service and staple the resulting ticket to the DMG.
# Notary credentials come from NOTARY_APPLE_ID / NOTARY_APP_PASSWORD /
# NOTARY_TEAM_ID, or a stored keychain profile (name: NOTARY_KEYCHAIN_PROFILE
# in Scripts/config.sh, default "notarize").
notarize:
	APP_VERSION="$(VERSION)" APP_BUILD_NUMBER="$(APP_BUILD_NUMBER)" SIGNING_IDENTITY="$(SIGNING_IDENTITY)" $(MAKE) dmg
	bash Scripts/notarize_dmg.sh

# Publish a notarized DMG and Sparkle-signed app archive + appcast to GitHub.
# Run AFTER 'make notarize'. The version is shared with the built app.
release:
	APP_VERSION="$(VERSION)" APP_BUILD_NUMBER="$(APP_BUILD_NUMBER)" NOTES="$(NOTES)" bash Scripts/publish_release.sh

# Sparkle stores its EdDSA private key in the login keychain. Copy the public
# key printed by this command into SPARKLE_PUBLIC_KEY in Scripts/config.sh.
sparkle-keys:
	swift package resolve
	.build/artifacts/sparkle/Sparkle/bin/generate_keys

run: build
	open build/$(APP_NAME).app

clean:
	rm -rf build /tmp/$(APP_NAME_SAFE)_DMG_Staging
