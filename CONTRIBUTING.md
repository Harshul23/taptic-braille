# Contributing to Taptic Braille

Thanks for your interest in **Taptic Braille (BraillePad)**! Feedback from people who read, teach, or build accessibility tools for Braille is just as valuable as code contributions.

## Ways to Contribute

* **Tactile & UX Feedback:** Open an issue sharing what worked, what felt ambiguous, or how dot spacing, guide ticks, or buzz intervals feel on your MacBook trackpad.
* **Bug Reports:** Include your macOS version, MacBook model (Apple Silicon vs. Intel), and Trackpad settings.
* **Pull Requests:** Help tackle items from the roadmap in `README.md`, such as background touch capture, Accessibility (`AXUIElement`) streaming, Grade 2 Braille, or printable tactile stencils.

## Local Development

1. Fork and clone the repository:
   ```bash
   git clone https://github.com/Harshul23/taptic-braille.git
   cd taptic-braille
   ```
2. Compile with warnings treated as errors before submitting changes:
   ```bash
   swiftc -warnings-as-errors braille_pad.swift -o braille_pad
   ```
3. Run and test directly on a Force Touch trackpad:
   ```bash
   ./braille_pad
   ```
4. Keep changes focused and ensure `braille_pad` (compiled binary) is not committed.
