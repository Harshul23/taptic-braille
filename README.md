# Taptic Braille (BraillePad)

[![Platform: macOS](https://img.shields.io/badge/platform-macOS-000000?logo=apple)](https://www.apple.com/macos/)
[![Language: Swift](https://img.shields.io/badge/language-Swift-F05138?logo=swift&logoColor=white)](https://swift.org/)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

An experimental macOS prototype that turns a MacBook's Force Touch trackpad into a tactile Braille reader using Apple's Taptic Engine.

Instead of raising physical pins like a refreshable Braille display, **BraillePad** maps 1 or 3 Braille cells across the trackpad glass and fires distinct haptic waveforms as your fingertip scans across dots and cell boundaries.

> **Reality check:** This is an early open-source experiment, not a replacement for VoiceOver or dedicated mechanical Braille displays. VoiceOver is much faster for everyday reading. The goal is to explore whether built-in laptop haptics can be useful for **Braille learners**, **deafblind experimentation**, or **silent quick checks** (like 2FA codes or short messages) with zero extra hardware.

---

## Demo

![Taptic Braille gesture and BraillePad 3-cell strip demo](assets/demo.gif)

* [Watch full-resolution screen recording (`assets/demo.mov`)](assets/demo.mov)
* [Open interactive HTML/SVG gesture preview (`braillepad_demo.html`)](braillepad_demo.html)

---

## How It Feels (Tactile Language)

Because a MacBook trackpad has a single Taptic Engine, you read with **one finger** by scanning across the glass (resting your thumb on the aluminum bezel helps keep spatial orientation):

* **Raised dot:** Continuous firm buzz (Taptic pattern `6`, repeating every `32ms` by default; adjustable from `18ms` to `80ms`)
* **Empty dot slot (Guide ON):** Faint single tick (pattern `3`) so you can locate rows/columns with your eyes closed
* **Cell divider (3-cell mode):** Medium click (pattern `4`) when crossing between adjacent cells
* **Page turn:** Crisp double-click (`4` → `6`), or a soft double-bump (`3` → `3`) at the start/end of text or on an empty clipboard

---

## Quick Start

### Requirements
* A MacBook with a Force Touch trackpad (Apple Silicon or Intel)
* macOS Command Line Tools (`xcode-select --install`)
* **Important:** Enable **System Settings → Trackpad → Point & Click → Force Click and haptic feedback** (otherwise the Taptic Engine will stay silent)

### Build & Run
Single-file Swift, zero external dependencies, no Xcode project required:

```bash
git clone https://github.com/Harshul23/taptic-braille.git
cd taptic-braille
swiftc braille_pad.swift -o braille_pad && ./braille_pad
```

Or using `make`:

```bash
make run
```

When the window opens, the system cursor locks and hides automatically so your finger can scan the full trackpad without drifting out of the window. Press **`Esc`** anytime to free your cursor, and click back inside the window to re-lock.

---

## Controls

| Input | Action |
|---|---|
| **1-finger slide** | Scan Braille dots across the trackpad |
| **2-finger swipe Left / Right** (or `←` / `→`) | Next / previous characters |
| **`V`** (or `Cmd + V`) | Load text from your clipboard (supports `a–z`, `.`, `,`, `?`, `!`, `-`, spaces, and numbers with `#` prefix) |
| **`M`** | Toggle between **3-cell** and **1-cell** layout |
| **`B`** | Toggle **Blind Mode** (hides visual dots and text) |
| **`1`** | Toggle **Guide Ticks** on empty dot slots |
| **`[` / `]`** | Tighten or loosen the raised-dot buzz interval (`18ms`–`80ms`) |
| **`R`** | Jump back to the start of the text |
| **`Esc`** | Unlock and show the system cursor |

---

## How It Works Under the Hood

* Reads raw `0.0–1.0` physical touch coordinates via AppKit's `NSTouch.normalizedPosition` (`.indirect` touch type).
* Dynamically loads Apple's private `MultitouchSupport.framework` (`MTDeviceCreateList`, `MTDeviceGetDeviceID`, `MTActuatorCreateFromDeviceID`, `MTActuatorOpen`, `MTActuatorActuate`, `MTActuatorClose`) at runtime to trigger low-latency Taptic Engine clicks directly, bypassing `NSHapticFeedbackManager` throttling.
* Uses `CGAssociateMouseAndMouseCursorPosition(0)` and `NSCursor.hide()` to freeze the system cursor while scanning.

---

## Project Structure

```text
taptic-braille/
├── braille_pad.swift       # Native macOS AppKit + MultitouchSupport Braille reader
├── braillepad_demo.html    # Standalone HTML/SVG/JS gesture & 3-cell strip preview
├── assets/
│   ├── demo.gif            # Inline README demo animation
│   └── demo.mov            # Full-resolution 60fps screen recording
├── Makefile                # Convenience build/run/clean targets
├── CONTRIBUTING.md         # Guidelines for contributors and Braille testers
├── LICENSE                 # MIT License
└── README.md
```

---

## Roadmap & Contributing

You don't need to be a Swift expert—feedback from people who read or teach Braille is just as valuable as PRs. See [CONTRIBUTING.md](CONTRIBUTING.md) to get started. Ideas on the roadmap:

* [ ] **Background touch capture** via `MultitouchSupport` callbacks (eliminating the need for cursor locking)
* [ ] **Screen-to-Braille** using macOS Accessibility (`AXUIElement`) to stream selected/focused text from any app
* [ ] **Grade 2 (contracted) Braille** support (e.g., via `liblouis`)
* [ ] **Printable/cuttable tactile stencil** templates (thin vinyl/paper overlays with 2×3 guides to prevent finger drift)
* [ ] **Proper `.app` bundle** and menu bar toggle

---

## License

Licensed under the [MIT License](LICENSE).
