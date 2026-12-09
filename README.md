# Taptic Braille (BraillePad)

[![Platform: macOS](https://img.shields.io/badge/platform-macOS-000000?logo=apple)](https://www.apple.com/macos/)
[![Language: Swift](https://img.shields.io/badge/language-Swift-F05138?logo=swift&logoColor=white)](https://swift.org/)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Latest Release](https://img.shields.io/github/v/release/Harshul23/taptic-braille?label=download)](https://github.com/Harshul23/taptic-braille/releases/latest)

An experimental macOS app that turns a MacBook Force Touch trackpad into a tactile Braille reader using Apple's Taptic Engine.

**[Download the latest Universal Mac build (Apple Silicon and Intel, macOS 13+)](https://github.com/Harshul23/taptic-braille/releases/latest)** — no Xcode or Command Line Tools required.

Instead of raising physical pins like a refreshable Braille display, **BraillePad** maps 1 or 3 Braille cells across the trackpad glass and fires distinct haptic waveforms as your fingertip scans across dots and cell boundaries. It also posts VoiceOver accessibility announcements and prints status updates to Terminal when changing pages, pasting text, or toggling modes.

> **Reality check:** This is an early open-source experiment, not a replacement for VoiceOver or dedicated mechanical Braille displays. VoiceOver is much faster for everyday reading. The goal is to explore whether built-in laptop haptics can be useful for **Braille learners**, **deafblind experimentation**, or **silent quick checks** (like 2FA codes or short messages) with zero extra hardware.

---

## VoiceOver Users and Trackpad Setup

> **VoiceOver users:** Turn off VoiceOver trackpad gestures (**Trackpad Commander**) before scanning by holding your VoiceOver modifier (`Control + Option` or `Caps Lock`) and rotating two fingers counterclockwise (rotate clockwise to turn them back on). You can also toggle VoiceOver with `Command + F5` or by holding `Command` and pressing Touch ID three times.

### Requirements

* A MacBook with a Force Touch trackpad (Apple Silicon or Intel) running macOS 13 or later
* **Required Trackpad Setting:** Enable **System Settings → Trackpad → Point & Click → Force Click and haptic feedback** (otherwise the Taptic Engine will stay silent)

---

## Quick Start

### Option 1: Download the Prebuilt Universal Release (No Developer Tools Needed)

Both release archives are Universal Binaries (`arm64` + `x86_64`) targeting macOS 13 and later, with SHA-256 checksums published in the [Latest Release](https://github.com/Harshul23/taptic-braille/releases/latest):

* **`BraillePad-macOS.zip`** — Ready-to-open `BraillePad.app` bundle (drag to **Applications**).
* **`braille_pad-macOS.zip`** — Standalone `braille_pad` command-line binary.

Because the prebuilt downloads are not signed with a paid Apple Developer ID, macOS Gatekeeper tags browser downloads with `com.apple.quarantine` (and on macOS Sequoia and later, the old right-click Open shortcut no longer bypasses it). Unlock the downloaded build using either method:

* **Terminal way (fastest for VoiceOver users):**

  For the standalone `braille_pad` binary (assuming you unzipped it in `Downloads`; replace with the folder where you unzipped it if different):
  ```bash
  cd ~/Downloads
  chmod +x braille_pad
  xattr -d com.apple.quarantine braille_pad
  ./braille_pad
  ```

  Or for `BraillePad.app` (in `Downloads`, or replace with `/Applications` if you moved it there):
  ```bash
  cd ~/Downloads
  xattr -dr com.apple.quarantine BraillePad.app
  open BraillePad.app
  ```

* **GUI way:** Open the app or binary once to trigger the Gatekeeper prompt, click **Done**, then open **System Settings → Privacy & Security**, scroll to the bottom, and click **Open Anyway**.

### Option 2: Build and Run from Source

Copy and paste this single block into Terminal:

```bash
git clone https://github.com/Harshul23/taptic-braille.git
cd taptic-braille
swiftc braille_pad.swift -o braille_pad && ./braille_pad
```

> **Note on Command Line Tools:** If you have never compiled code on your Mac, running `swiftc` for the first time will open an Apple system dialog asking to install Command Line Tools (you can also install them beforehand by running `xcode-select --install`).

To build a universal `.app` bundle locally instead, run:

```bash
make app
```

When BraillePad launches, it automatically focuses its window and locks and hides the system cursor so your finger can scan the full trackpad without drifting out of the window. Press **`Esc`** anytime to unlock the cursor, click inside the window to re-lock, or press **`Command + Q`** to quit and restore the cursor.

---

## Demo

![Side-by-side macOS demo showing a fingertip scanning across a white trackpad outline on the left while a synchronized BraillePad three-cell window on the right highlights the raised cyan Braille dots for the letters H, E, and L, triggers yellow tactile buzz indicators, and switches to the next page with a two-finger swipe.](assets/demo.gif)

* [Watch full-resolution screen recording (MOV)](assets/demo.mov)

---

## How It Feels (Tactile Language)

Because a MacBook trackpad has a single Taptic Engine, you read with **one finger** by scanning across the glass (resting your thumb on the aluminum bezel helps keep spatial orientation):

* **Raised dot:** Continuous firm buzz (Taptic pattern `6`, repeating every `32ms` by default; adjustable from `18ms` to `80ms`)
* **Empty dot slot (Guide ON):** Faint single tick (pattern `3`) so you can locate rows and columns with your eyes closed
* **Cell divider (3-cell mode):** Medium click (pattern `4`) when crossing between adjacent cells
* **Page turn:** Crisp double-click (`4` then `6`), or a soft double-bump (`3` then `3`) at the start or end of text or when the clipboard is empty

---

## Keyboard Shortcuts and Trackpad Controls

| Input | Action |
|---|---|
| **1-finger slide** | Scan Braille dots across the trackpad |
| **2-finger swipe Left or Right** (or `Left Arrow` / `Right Arrow`) | Move to next or previous characters |
| **`V`** (or `Command + V`) | Load text from clipboard (supports `a–z`, `.`, `,`, `?`, `!`, `-`, spaces, and numbers with `#` prefix) |
| **`M`** | Toggle between **3-cell** and **1-cell** layout |
| **`B`** | Toggle **Blind Mode** (hides visual dots and text) |
| **`1`** | Toggle **Guide Ticks** on empty dot slots |
| **`[` or `]`** | Tighten or loosen the raised-dot buzz interval (`18ms` to `80ms`) |
| **`R`** | Jump back to the start of the text |
| **`Esc`** | Unlock and show the system mouse cursor |
| **`Command + Q`** (or `Control + C` in Terminal) | Quit BraillePad and unlock the system mouse cursor |

---

## How It Works Under the Hood

* Reads raw `0.0–1.0` physical touch coordinates via AppKit's `NSTouch.normalizedPosition` (`.indirect` touch type).
* Dynamically loads Apple's private `MultitouchSupport.framework` (`MTDeviceCreateList`, `MTDeviceGetDeviceID`, `MTActuatorCreateFromDeviceID`, `MTActuatorOpen`, `MTActuatorActuate`, `MTActuatorClose`) at runtime to trigger low-latency Taptic Engine clicks directly, bypassing `NSHapticFeedbackManager` throttling.
* Uses `CGAssociateMouseAndMouseCursorPosition(0)` and `NSCursor.hide()` to freeze the cursor while scanning, and restores it via `Esc`, `Command + Q`, window close, app resign-active, `SIGINT`/`SIGTERM`, and `atexit`.
* Announces page turns, clipboard loads, and mode switches via `NSAccessibility.post` (`.announcementRequested`) and `stdout`.

---

## Project Files

* `braille_pad.swift` — Native macOS AppKit and `MultitouchSupport` Braille reader source
* `Info.plist` — macOS bundle metadata for packaging `BraillePad.app`
* `Makefile` — Build targets for the CLI binary (`make`), universal binary (`make universal`), `.app` bundle (`make app`), and release archives with SHA-256 checksums (`make zip`)
* `assets/demo.gif` — Inline animated preview of the 3-cell tactile scan
* `assets/demo.mov` — Full-resolution 60fps screen recording
* `CONTRIBUTING.md` — Guidelines for contributors and Braille testers
* `LICENSE` — MIT License

---

## Roadmap and Contributing

You don't need to be a Swift expert—feedback from people who read or teach Braille is just as valuable as pull requests. See [CONTRIBUTING.md](CONTRIBUTING.md) to get started. Ideas on the roadmap:

* Background touch capture via `MultitouchSupport` callbacks (allowing scanning without a focused window)
* Screen-to-Braille using macOS Accessibility (`AXUIElement`) to stream selected or focused text from any app
* Grade 2 (contracted) Braille support (for example, via `liblouis`)
* Printable or cuttable tactile stencil templates (thin vinyl or paper overlays with 2x3 guides to prevent finger drift)
* Menu bar toggle and notarized release builds

---

## License

Licensed under the [MIT License](LICENSE).
