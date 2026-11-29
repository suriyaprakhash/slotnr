.PHONY: all build dmg run clean icons

all: dmg

icons:
	bash Scripts/generate_icons.sh

build:
	bash Scripts/build_app.sh

dmg: build
	bash Scripts/package_dmg.sh

run: build
	open build/Slotnr.app

clean:
	rm -rf build /tmp/Slotnr* /tmp/clang-cache
