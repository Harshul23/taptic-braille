import Cocoa
import Darwin

final class TapticEngine {
    private typealias CreateListFn = @convention(c) () -> Unmanaged<CFArray>?
    private typealias GetDeviceIDFn = @convention(c) (UnsafeRawPointer, UnsafeMutablePointer<UInt64>) -> Int32
    private typealias CreateActuatorFn = @convention(c) (UInt64) -> UnsafeMutableRawPointer?
    private typealias OpenFn = @convention(c) (UnsafeMutableRawPointer) -> Int32
    private typealias ActuateFn = @convention(c) (UnsafeMutableRawPointer, Int32, UInt32, Float, Float) -> Int32
    private typealias CloseFn = @convention(c) (UnsafeMutableRawPointer) -> Int32

    private var actuator: UnsafeMutableRawPointer?
    private var actuateFn: ActuateFn?
    private var closeFn: CloseFn?

    init() {
        let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
        guard let handle = dlopen(path, RTLD_NOW) else {
            print("[Taptic] Failed to open MultitouchSupport.framework")
            return
        }

        func load<T>(_ name: String, as type: T.Type) -> T? {
            guard let sym = dlsym(handle, name) else { return nil }
            return unsafeBitCast(sym, to: type)
        }

        guard let createList = load("MTDeviceCreateList", as: CreateListFn.self),
              let getDeviceID = load("MTDeviceGetDeviceID", as: GetDeviceIDFn.self),
              let createActuator = load("MTActuatorCreateFromDeviceID", as: CreateActuatorFn.self),
              let openActuator = load("MTActuatorOpen", as: OpenFn.self),
              let actuate = load("MTActuatorActuate", as: ActuateFn.self),
              let close = load("MTActuatorClose", as: CloseFn.self),
              let list = createList()?.takeRetainedValue(), CFArrayGetCount(list) > 0,
              let device = CFArrayGetValueAtIndex(list, 0) else {
            print("[Taptic] Failed to initialize trackpad actuator")
            return
        }

        var deviceID: UInt64 = 0
        _ = getDeviceID(device, &deviceID)

        guard let act = createActuator(deviceID), openActuator(act) == 0 else {
            print("[Taptic] Failed to open actuator")
            return
        }

        self.actuator = act
        self.actuateFn = actuate
        self.closeFn = close
        print("[Taptic] Ready (deviceID: \(deviceID))")
    }

    func click(pattern: Int32) {
        guard let act = actuator, let actuate = actuateFn else { return }
        _ = actuate(act, pattern, 0, 0.0, 0.0)
    }

    deinit {
        if let act = actuator, let close = closeFn {
            _ = close(act)
        }
    }
}

struct BrailleCell {
    let label: String
    let dots: Set<Int>
}

let brailleLetters: [Character: Set<Int>] = [
    "a": [1],             "b": [1, 2],          "c": [1, 4],          "d": [1, 4, 5],
    "e": [1, 5],          "f": [1, 2, 4],       "g": [1, 2, 4, 5],    "h": [1, 2, 5],
    "i": [2, 4],          "j": [2, 4, 5],       "k": [1, 3],          "l": [1, 2, 3],
    "m": [1, 3, 4],       "n": [1, 3, 4, 5],    "o": [1, 3, 5],       "p": [1, 2, 3, 4],
    "q": [1, 2, 3, 4, 5], "r": [1, 2, 3, 5],    "s": [2, 3, 4],       "t": [2, 3, 4, 5],
    "u": [1, 3, 6],       "v": [1, 2, 3, 6],    "w": [2, 4, 5, 6],    "x": [1, 3, 4, 6],
    "y": [1, 3, 4, 5, 6], "z": [1, 3, 5, 6],
    ".": [2, 5, 6],       ",": [2],             "?": [2, 3, 6],       "!": [2, 3, 5],
    "-": [3, 6],          " ": []
]

let brailleDigits: [Character: Set<Int>] = [
    "1": [1],       "2": [1, 2],    "3": [1, 4],    "4": [1, 4, 5], "5": [1, 5],
    "6": [1, 2, 4], "7": [1, 2, 4, 5], "8": [1, 2, 5], "9": [2, 4], "0": [2, 4, 5]
]

func encodeBraille(_ text: String) -> [BrailleCell] {
    var cells: [BrailleCell] = []
    var inNumberRun = false
    var lastWasSpace = true

    for ch in text.lowercased() {
        if ch.isWhitespace {
            if !lastWasSpace {
                cells.append(BrailleCell(label: "␣", dots: []))
                lastWasSpace = true
            }
            inNumberRun = false
        } else if let dDots = brailleDigits[ch] {
            if !inNumberRun {
                cells.append(BrailleCell(label: "#", dots: [3, 4, 5, 6]))
                inNumberRun = true
            }
            cells.append(BrailleCell(label: String(ch), dots: dDots))
            lastWasSpace = false
        } else if let dots = brailleLetters[ch] {
            inNumberRun = false
            cells.append(BrailleCell(label: String(ch), dots: dots))
            lastWasSpace = false
        }
    }

    if cells.isEmpty {
        return [BrailleCell(label: "␣", dots: [])]
    }
    return cells
}

struct HitTarget: Equatable {
    let cellIndex: Int
    let dotNumber: Int
}

class BrailleReaderView: NSView {
    let taptic = TapticEngine()

    var sourceText = "hello world from macbook"
    var cells: [BrailleCell] = []
    var pageStart = 0
    var cellsPerPage = 3  // Toggle between 3 and 1 with 'M'

    var fingerPos: CGPoint? = nil
    var currentTarget: HitTarget? = nil
    var currentCellZone: Int? = nil

    // Two-finger swipe state
    var twoFingerStartX: CGFloat? = nil
    var twoFingerSwiped = false

    // Tactile settings
    var cursorLocked = false
    var guideTicksEnabled = true
    var blindMode = false
    var buzzInterval: TimeInterval = 0.032 // Tighter texture at pattern 6; adjust with [ and ]
    var buzzTimer: Timer?

    let trackpadAspect: CGFloat = 1.5

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        self.allowedTouchTypes = [.indirect]
        self.wantsRestingTouches = false
        self.cells = encodeBraille(sourceText)
    }

    required init?(coder: NSCoder) { fatalError() }
    override var acceptsFirstResponder: Bool { true }

    // MARK: - Cursor Lock

    func setCursorLock(_ lock: Bool) {
        guard lock != cursorLocked else { return }
        cursorLocked = lock
        if lock {
            if let win = self.window, let screenH = NSScreen.main?.frame.height {
                let f = win.frame
                CGWarpMouseCursorPosition(CGPoint(x: f.midX, y: screenH - f.midY))
            }
            CGAssociateMouseAndMouseCursorPosition(0)
            NSCursor.hide()
        } else {
            CGAssociateMouseAndMouseCursorPosition(1)
            NSCursor.unhide()
            stopBuzz()
        }
        needsDisplay = true
    }

    // MARK: - Haptic Patterns

    private func startBuzz() {
        stopBuzz()
        taptic.click(pattern: 6)
        buzzTimer = Timer.scheduledTimer(withTimeInterval: buzzInterval, repeats: true) { [weak self] _ in
            self?.taptic.click(pattern: 6)
        }
    }

    private func stopBuzz() {
        buzzTimer?.invalidate()
        buzzTimer = nil
    }

    private func firePageTurn(success: Bool) {
        stopBuzz()
        if success {
            taptic.click(pattern: 4)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                self.taptic.click(pattern: 6)
            }
        } else {
            // Soft double-bump when hitting start/end of text
            taptic.click(pattern: 3)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                self.taptic.click(pattern: 3)
            }
        }
    }

    // MARK: - Navigation & Clipboard

    private func nextChunk() {
        if pageStart + cellsPerPage < cells.count {
            pageStart += cellsPerPage
            firePageTurn(success: true)
        } else {
            firePageTurn(success: false)
        }
        currentTarget = nil
        needsDisplay = true
    }

    private func prevChunk() {
        if pageStart > 0 {
            pageStart = max(0, pageStart - cellsPerPage)
            firePageTurn(success: true)
        } else {
            firePageTurn(success: false)
        }
        currentTarget = nil
        needsDisplay = true
    }

    private func loadClipboard() {
        guard let str = NSPasteboard.general.string(forType: .string)?
            .trimmingCharacters(in: .whitespacesAndNewlines), !str.isEmpty else {
            firePageTurn(success: false)
            return
        }
        sourceText = str
        cells = encodeBraille(str)
        pageStart = 0
        currentTarget = nil
        firePageTurn(success: true)
        needsDisplay = true
    }

    // MARK: - Geometry

    private func dotCoordinates(for cellSlot: Int) -> [Int: CGPoint] {
        let ys: [CGFloat] = [0.78, 0.50, 0.22]
        if cellsPerPage == 1 {
            return [
                1: CGPoint(x: 0.36, y: ys[0]), 4: CGPoint(x: 0.64, y: ys[0]),
                2: CGPoint(x: 0.36, y: ys[1]), 5: CGPoint(x: 0.64, y: ys[1]),
                3: CGPoint(x: 0.36, y: ys[2]), 6: CGPoint(x: 0.64, y: ys[2])
            ]
        } else {
            let slotWidth = 1.0 / CGFloat(cellsPerPage)
            let cx = slotWidth * (CGFloat(cellSlot) + 0.5)
            let dx: CGFloat = 0.065
            return [
                1: CGPoint(x: cx - dx, y: ys[0]), 4: CGPoint(x: cx + dx, y: ys[0]),
                2: CGPoint(x: cx - dx, y: ys[1]), 5: CGPoint(x: cx + dx, y: ys[1]),
                3: CGPoint(x: cx - dx, y: ys[2]), 6: CGPoint(x: cx + dx, y: ys[2])
            ]
        }
    }

    private var hitRadius: CGFloat {
        cellsPerPage == 1 ? 0.11 : 0.072
    }

    // MARK: - Touch & Mouse Events

    override func mouseDown(with event: NSEvent) {
        if !cursorLocked { setCursorLock(true) }
    }

    override func touchesBegan(with event: NSEvent) { handleTouches(event) }
    override func touchesMoved(with event: NSEvent) { handleTouches(event) }
    override func touchesEnded(with event: NSEvent) { handleTouches(event) }
    override func touchesCancelled(with event: NSEvent) { resetTouchState() }

    private func resetTouchState() {
        fingerPos = nil
        currentTarget = nil
        currentCellZone = nil
        twoFingerStartX = nil
        twoFingerSwiped = false
        stopBuzz()
        needsDisplay = true
    }

    private func handleTouches(_ event: NSEvent) {
        let touches = Array(event.touches(matching: .touching, in: self))

        if touches.isEmpty {
            resetTouchState()
            return
        }

        // Two-finger horizontal swipe -> advance / rewind Braille strip
        if touches.count == 2 {
            stopBuzz()
            currentTarget = nil
            let avgX = (touches[0].normalizedPosition.x + touches[1].normalizedPosition.x) / 2.0
            if let startX = twoFingerStartX {
                let dx = avgX - startX
                if !twoFingerSwiped && abs(dx) > 0.14 {
                    twoFingerSwiped = true
                    if dx < 0 {
                        nextChunk() // Swipe left = next characters
                    } else {
                        prevChunk() // Swipe right = previous characters
                    }
                }
            } else {
                twoFingerStartX = avgX
            }
            return
        }

        // Ignore single-finger leftover right after a two-finger swipe until lifted
        if twoFingerSwiped || touches.count > 2 { return }

        // Single-finger tactile scanning
        let pos = touches[0].normalizedPosition
        fingerPos = pos

        // Subtle boundary click when crossing between adjacent cells in 3-cell mode
        if cellsPerPage > 1 {
            let zone = min(cellsPerPage - 1, max(0, Int(pos.x * CGFloat(cellsPerPage))))
            if let prevZone = currentCellZone, prevZone != zone {
                taptic.click(pattern: 4)
            }
            currentCellZone = zone
        }

        // Check dot hitboxes across visible cells
        var hit: HitTarget? = nil
        for slot in 0..<cellsPerPage {
            let idx = pageStart + slot
            guard idx < cells.count else { break }
            let coords = dotCoordinates(for: slot)
            for (dotNum, center) in coords {
                let dx = (pos.x - center.x) * trackpadAspect
                let dy = (pos.y - center.y)
                if hypot(dx, dy) <= hitRadius {
                    hit = HitTarget(cellIndex: idx, dotNumber: dotNum)
                    break
                }
            }
            if hit != nil { break }
        }

        if hit != currentTarget {
            currentTarget = hit
            stopBuzz()

            if let target = hit {
                let isRaised = cells[target.cellIndex].dots.contains(target.dotNumber)
                if isRaised {
                    startBuzz()
                } else if guideTicksEnabled {
                    taptic.click(pattern: 3)
                }
            }
        }

        needsDisplay = true
    }

    // MARK: - Keyboard Controls

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 53: // Esc
            setCursorLock(false)
            return
        case 123: // Left Arrow
            prevChunk()
            return
        case 124: // Right Arrow
            nextChunk()
            return
        default:
            break
        }

        guard let chars = event.charactersIgnoringModifiers?.lowercased(), let ch = chars.first else { return }

        switch ch {
        case "v": // V or Cmd+V -> load clipboard text
            loadClipboard()
        case "m": // Toggle 3-cell vs 1-cell
            cellsPerPage = (cellsPerPage == 3) ? 1 : 3
            pageStart = min(pageStart, max(0, cells.count - 1))
            currentTarget = nil
            currentCellZone = nil
            needsDisplay = true
        case "b": // Toggle Blind Mode
            blindMode.toggle()
            needsDisplay = true
        case "1": // Toggle empty-dot guide ticks
            guideTicksEnabled.toggle()
            needsDisplay = true
        case "[": // Faster / tighter buzz texture
            buzzInterval = max(0.018, buzzInterval - 0.005)
            taptic.click(pattern: 6)
            needsDisplay = true
        case "]": // Slower / distinct-tap buzz
            buzzInterval = min(0.080, buzzInterval + 0.005)
            taptic.click(pattern: 6)
            needsDisplay = true
        case "r": // Reset to start of text
            pageStart = 0
            firePageTurn(success: true)
            needsDisplay = true
        default:
            break
        }
    }

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        NSColor(calibratedWhite: 0.10, alpha: 1.0).setFill()
        dirtyRect.fill()

        // Vertical cell dividers in 3-cell mode
        if cellsPerPage > 1 {
            NSColor(calibratedWhite: 0.22, alpha: 1.0).setStroke()
            for i in 1..<cellsPerPage {
                let x = bounds.width * CGFloat(i) / CGFloat(cellsPerPage)
                let line = NSBezierPath()
                line.move(to: CGPoint(x: x, y: 55))
                line.line(to: CGPoint(x: x, y: bounds.height - 85))
                line.lineWidth = 1.5
                line.stroke()
            }
        }

        // Draw Braille cells
        for slot in 0..<cellsPerPage {
            let idx = pageStart + slot
            let cell = idx < cells.count ? cells[idx] : BrailleCell(label: "", dots: [])
            let coords = dotCoordinates(for: slot)
            let dotR: CGFloat = cellsPerPage == 1 ? 28 : 18

            for (dotNum, norm) in coords {
                let pt = CGPoint(x: norm.x * bounds.width, y: norm.y * bounds.height)
                let path = NSBezierPath(ovalIn: CGRect(x: pt.x - dotR, y: pt.y - dotR, width: dotR * 2, height: dotR * 2))

                if blindMode {
                    NSColor(calibratedWhite: 0.24, alpha: 1.0).setStroke()
                    path.lineWidth = 1.5
                    path.stroke()
                } else if cell.dots.contains(dotNum) {
                    NSColor.systemCyan.setFill()
                    path.fill()
                } else {
                    NSColor(calibratedWhite: 0.30, alpha: 1.0).setStroke()
                    path.lineWidth = 1.5
                    path.stroke()
                }
            }

            // Character label below each cell
            if !blindMode && !cell.label.isEmpty {
                let slotWidth = bounds.width / CGFloat(cellsPerPage)
                let cx = slotWidth * (CGFloat(slot) + 0.5)
                let labelStr = cell.label.uppercased()
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.monospacedSystemFont(ofSize: 20, weight: .bold),
                    .foregroundColor: NSColor.systemCyan
                ]
                let size = labelStr.size(withAttributes: attrs)
                labelStr.draw(at: CGPoint(x: cx - size.width / 2, y: 46), withAttributes: attrs)
            }
        }

        // Live finger dot
        if let f = fingerPos, !blindMode {
            let pt = CGPoint(x: f.x * bounds.width, y: f.y * bounds.height)
            let dot = NSBezierPath(ovalIn: CGRect(x: pt.x - 8, y: pt.y - 8, width: 16, height: 16))
            NSColor.systemYellow.setFill()
            dot.fill()
        }

        // Top HUD: progress + active text preview
        let endIdx = min(pageStart + cellsPerPage, cells.count)
        let activeSlice = cells[pageStart..<endIdx].map { $0.label }.joined()
        let preview = blindMode ? "BLIND MODE (Press B to reveal)" : "[\(activeSlice.uppercased())]   \(pageStart + 1)-\(endIdx) / \(cells.count)"
        preview.draw(at: CGPoint(x: 20, y: bounds.height - 34), withAttributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 16, weight: .bold),
            .foregroundColor: NSColor.white
        ])

        let lockText = cursorLocked ? "LOCKED (Esc)" : "UNLOCKED (Click)"
        let buzzMs = Int(round(buzzInterval * 1000))
        let meta = "\(lockText) | \(cellsPerPage)-CELL | Buzz: \(buzzMs)ms | Guide: \(guideTicksEnabled ? "ON" : "OFF")"
        meta.draw(at: CGPoint(x: 20, y: bounds.height - 56), withAttributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .semibold),
            .foregroundColor: cursorLocked ? NSColor.systemGreen : NSColor.systemOrange
        ])

        let controls = "2-Finger Swipe / ←→: page | V: paste clipboard | M: 1/3-cell | B: blind | [ ]: buzz speed | 1: guide"
        controls.draw(at: CGPoint(x: 20, y: 14), withAttributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 11, weight: .regular),
            .foregroundColor: NSColor.lightGray
        ])
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    let view: BrailleReaderView
    init(view: BrailleReaderView) { self.view = view }

    func applicationDidBecomeActive(_ notification: Notification) { view.setCursorLock(true) }
    func applicationWillResignActive(_ notification: Notification) { view.setCursorLock(false) }
    func applicationWillTerminate(_ notification: Notification) { view.setCursorLock(false) }
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)

let window = NSWindow(
    contentRect: NSRect(x: 0, y: 0, width: 740, height: 440),
    styleMask: [.titled, .closable, .miniaturizable],
    backing: .buffered,
    defer: false
)
window.title = "BraillePad Reader"
window.center()

let view = BrailleReaderView(frame: window.contentView!.bounds)
let delegate = AppDelegate(view: view)
app.delegate = delegate

window.contentView = view
window.makeKeyAndOrderFront(nil)
window.makeFirstResponder(view)
app.activate(ignoringOtherApps: true)
app.run()