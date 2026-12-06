.PHONY: all build dmg notarize release run clean icons

# Developer ID identity used for real (notarizable) release builds.
SIGNING_IDENTITY ?= Developer ID Application: Suriya Prakhash Deenadayalan (UQ92H5QZKS)

# Version for the GitHub release tag; read from the app unless overridden.
VERSION ?= $(shell plutil -extract CFBundleShortVersionString raw Resources/Info.plist)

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
# NOTARY_TEAM_ID, or a stored keychain profile (default name: "notarize").
notarize:
	SIGNING_IDENTITY="$(SIGNING_IDENTITY)" $(MAKE) dmg
	bash Scripts/notarize_dmg.sh

# Publish the notarized build/Slotnr.dmg to a GitHub release. Run AFTER
# 'make notarize'. Version comes from Resources/Info.plist unless overridden
# (VERSION=x.y.z make release); optional release notes: NOTES="..." make release.
release:
	@test -f build/Slotnr.dmg || { echo "❌ build/Slotnr.dmg not found — run 'make notarize' first."; exit 1; }
	@echo "🔎 Validating stapled notarization ticket..."
	xcrun stapler validate build/Slotnr.dmg
	@echo "🚀 Creating GitHub release v$(VERSION)..."
	gh release create v$(VERSION) build/Slotnr.dmg --title "Slotnr $(VERSION)" $(if $(NOTES),--notes "$(NOTES)")
	@echo "✅ Release v$(VERSION) published with build/Slotnr.dmg"

run: build
	open build/Slotnr.app

clean:
	rm -rf build /tmp/Slotnr* /tmp/clang-cache
