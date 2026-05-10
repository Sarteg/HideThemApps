APP_NAME  = HideThemApps
BUNDLE_ID = com.hidethemapps.app
BUILD_DIR = .build/release
APP       = $(APP_NAME).app

.PHONY: build bundle run clean

build:
	swift build -c release 2>&1

bundle: build
	mkdir -p $(APP)/Contents/MacOS
	mkdir -p $(APP)/Contents/Resources
	cp $(BUILD_DIR)/$(APP_NAME) $(APP)/Contents/MacOS/
	cp Resources/Info.plist $(APP)/Contents/
	cp Resources/AppIcon.icns $(APP)/Contents/Resources/
	codesign -s - --force --deep $(APP)
	@echo "✓ Built and signed $(APP)"

run: bundle
	open $(APP)

dev:
	swift build 2>&1 && open .build/debug/$(APP_NAME) &

clean:
	rm -rf .build $(APP)
