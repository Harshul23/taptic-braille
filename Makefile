SWIFTC ?= swiftc
TARGET = braille_pad
SRC = braille_pad.swift

.PHONY: all build run clean

all: build

build:
	$(SWIFTC) -O $(SRC) -o $(TARGET)

run: build
	./$(TARGET)

clean:
	rm -f $(TARGET)
	rm -rf $(TARGET).dSYM
