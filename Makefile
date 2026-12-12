APP := build/MaxBar.app

.PHONY: app release install

app:
	swift build -c release -Xswiftc -gnone
	rm -rf $(APP)
	mkdir -p $(APP)/Contents/MacOS
	cp .build/release/MaxBar $(APP)/Contents/MacOS/
	ditto Contents $(APP)/Contents
	codesign --force --sign - $(APP)

# Developer ID signing, notarization and the DMG live in the account-level tool
# (github.com/max1874/apple-developer, `asc`), which builds from `make app`.
release:
	asc notarize maxbar

install:
	scripts/install-release.sh
