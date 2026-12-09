SWIFTC ?= swiftc
TARGET = braille_pad
SRC = braille_pad.swift
APP_NAME = BraillePad
APP_BUNDLE = build/$(APP_NAME).app
APP_ZIP = build/$(APP_NAME)-macOS.zip
CLI_ZIP = build/$(TARGET)-macOS.zip
MIN_MACOS = 13.0

.PHONY: all build universal app zip clean

all: build

build:
	$(SWIFTC) -O $(SRC) -o $(TARGET)

universal:
	mkdir -p build
	$(SWIFTC) -O -target arm64-apple-macos$(MIN_MACOS) $(SRC) -o build/$(TARGET)-arm64
	$(SWIFTC) -O -target x86_64-apple-macos$(MIN_MACOS) $(SRC) -o build/$(TARGET)-x86_64
	lipo -create build/$(TARGET)-arm64 build/$(TARGET)-x86_64 -output build/$(TARGET)
	chmod +x build/$(TARGET)
	rm -f build/$(TARGET)-arm64 build/$(TARGET)-x86_64

run: build
	./$(TARGET)

app: universal
	mkdir -p $(APP_BUNDLE)/Contents/MacOS $(APP_BUNDLE)/Contents/Resources
	cp build/$(TARGET) $(APP_BUNDLE)/Contents/MacOS/$(APP_NAME)
	cp Info.plist $(APP_BUNDLE)/Contents/Info.plist
	codesign --force --deep --sign - $(APP_BUNDLE)

zip: app
	rm -f $(APP_ZIP) $(CLI_ZIP)
	ditto -c -k --norsrc --keepParent $(APP_BUNDLE) $(APP_ZIP)
	ditto -c -k --norsrc build/$(TARGET) $(CLI_ZIP)
	shasum -a 256 $(APP_ZIP) $(CLI_ZIP)

clean:
	rm -rf $(TARGET) $(TARGET).dSYM build
