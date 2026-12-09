SWIFTC ?= swiftc
TARGET = braille_pad
SRC = braille_pad.swift
APP_NAME = BraillePad
APP_BUNDLE = build/$(APP_NAME).app
ZIP_ARCHIVE = build/$(APP_NAME)-macOS.zip
MIN_MACOS = 13.0

.PHONY: all build run app zip clean

all: build

build:
	$(SWIFTC) -O $(SRC) -o $(TARGET)

run: build
	./$(TARGET)

app:
	mkdir -p $(APP_BUNDLE)/Contents/MacOS $(APP_BUNDLE)/Contents/Resources
	$(SWIFTC) -O -target arm64-apple-macos$(MIN_MACOS) $(SRC) -o build/$(APP_NAME)-arm64
	$(SWIFTC) -O -target x86_64-apple-macos$(MIN_MACOS) $(SRC) -o build/$(APP_NAME)-x86_64
	lipo -create build/$(APP_NAME)-arm64 build/$(APP_NAME)-x86_64 -output $(APP_BUNDLE)/Contents/MacOS/$(APP_NAME)
	rm -f build/$(APP_NAME)-arm64 build/$(APP_NAME)-x86_64
	cp Info.plist $(APP_BUNDLE)/Contents/Info.plist
	codesign --force --deep --sign - $(APP_BUNDLE)

zip: app
	rm -f $(ZIP_ARCHIVE)
	ditto -c -k --keepParent $(APP_BUNDLE) $(ZIP_ARCHIVE)

clean:
	rm -rf $(TARGET) $(TARGET).dSYM build
