BINARY   := nihil
APP      := $(BINARY).app
CONTENTS := $(APP)/Contents
RELEASE  := .build/release/$(BINARY)

.PHONY: all build check lint format resolve test test-integration install clean deps hooks

# ─── Primary targets ────────────────────────────────────────────────────────

all: build

## build: Compile release binary and assemble nihil.app bundle.
build:
	swift build -c release
	@mkdir -p $(CONTENTS)/MacOS $(CONTENTS)/Resources
	@cp $(RELEASE) $(CONTENTS)/MacOS/$(BINARY)
	@cp Info.plist $(CONTENTS)/Info.plist
	@cp assets/AppIcon.icns $(CONTENTS)/Resources/AppIcon.icns 2>/dev/null || true
	@codesign --force --deep --sign - $(APP)
	@echo "✓ Built $(APP)"

## check: Type-check the project (debug build, faster than release).
check:
	swift build

## resolve: Download and resolve package dependencies.
resolve:
	swift package resolve

# ─── Quality ────────────────────────────────────────────────────────────────

## lint: Run SwiftLint in strict mode (warnings are errors).
lint:
	@which swiftlint > /dev/null || (echo "error: swiftlint not found. Run: make deps" && exit 1)
	swiftlint --strict

## format: Auto-format all Swift source files.
format:
	@which swift-format > /dev/null || (echo "error: swift-format not found. Run: make deps" && exit 1)
	swift-format format --in-place --recursive Sources/ Tests/

# ─── Tests ──────────────────────────────────────────────────────────────────

## test: Run unit tests (fast, no notification permission required).
##   Requires: full Xcode (not just Command Line Tools). See docs/build.md.
test:
	@xcode-select -p 2>/dev/null | grep -q "Xcode.app" || \
		(echo "error: Xcode not selected. Run: sudo xcode-select -s /Applications/Xcode.app/Contents/Developer" && exit 1)
	swift test --filter NihilCoreTests

## test-integration: Run integration tests (requires nihil to have notification permission).
##   Requires: full Xcode + notification permission granted in System Settings.
##   Grant permission: System Settings → Notifications → nihil → Allow Notifications
test-integration:
	@xcode-select -p 2>/dev/null | grep -q "Xcode.app" || \
		(echo "error: Xcode not selected. Run: sudo xcode-select -s /Applications/Xcode.app/Contents/Developer" && exit 1)
	swift test --filter NihilIntegrationTests

# ─── Install / uninstall ────────────────────────────────────────────────────

## install: Symlink the nihil binary into /usr/local/bin.
install: build
	@mkdir -p /usr/local/bin
	@ln -sf "$(PWD)/$(CONTENTS)/MacOS/$(BINARY)" /usr/local/bin/$(BINARY)
	@echo "✓ Installed $(BINARY) → /usr/local/bin/$(BINARY)"

## uninstall: Remove the symlink from /usr/local/bin.
uninstall:
	@rm -f /usr/local/bin/$(BINARY)
	@echo "✓ Uninstalled $(BINARY)"

# ─── Housekeeping ───────────────────────────────────────────────────────────

## deps: Install required development tools via Homebrew.
deps:
	@which swiftlint  > /dev/null || brew install swiftlint
	@which swift-format > /dev/null || brew install swift-format
	@echo "✓ Dependencies satisfied"

## hooks: Install git pre-commit hook (run once after cloning).
hooks:
	@chmod +x scripts/pre-commit
	@ln -sf "$(PWD)/scripts/pre-commit" .git/hooks/pre-commit
	@echo "✓ Installed pre-commit hook → .git/hooks/pre-commit"

## clean: Remove build artifacts and app bundle.
clean:
	rm -rf .build $(APP)
	@echo "✓ Cleaned"

## help: List available targets.
help:
	@grep -E '^## ' Makefile | sed 's/## //' | column -t -s ':'
