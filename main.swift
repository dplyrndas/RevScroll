// Reverses a wheel mouse's vertical scrolling; trackpads and Magic Mouse are left alone.
// No menu bar or Dock icon. Opening the app shows two checkboxes; Escape hides the window.
// Started at login (or with --hidden) it runs with no window at all. Build with ./build.sh
import AppKit
import ServiceManagement

var tap: CFMachPort?

func startTap() {
    tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .defaultTap,
        eventsOfInterest: 1 << CGEventType.scrollWheel.rawValue, callback: { _, type, event, _ in
        if type != .scrollWheel { if let t = tap { CGEvent.tapEnable(tap: t, enable: true) } }  // macOS switched us off
        else if event.getIntegerValueField(.scrollWheelEventIsContinuous) == 0 {                // wheel mouse, not trackpad
            event.setIntegerValueField(.scrollWheelEventDeltaAxis1, value: -event.getIntegerValueField(.scrollWheelEventDeltaAxis1))
        }
        return Unmanaged.passUnretained(event)
    }, userInfo: nil)
    guard let t = tap else { print("could not create the event tap"); return }
    CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, t, 0), .commonModes)
    print("running")
}

func stopTap() {
    if let t = tap { CFMachPortInvalidate(t); print("stopped") }
    tap = nil
}

final class Window: NSWindow {
    override func cancelOperation(_ sender: Any?) { close() }
    override func keyDown(with event: NSEvent) { if event.keyCode == 53 { close() } else { super.keyDown(with: event) } }
}

final class App: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var window: Window?
    var waiting: Timer?  // set while Run is ticked but Accessibility isn't granted yet
    let run = NSButton(checkboxWithTitle: "Run (reverse mouse wheel)", target: nil, action: nil)
    let login = NSButton(checkboxWithTitle: "Start at login", target: nil, action: nil)

    func applicationDidFinishLaunching(_ note: Notification) {
        let event = NSAppleEventManager.shared().currentAppleEvent
        let atLogin = event?.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
        if atLogin || CommandLine.arguments.contains("--hidden") { setRunning(true) } else { show() }
    }

    // opening the app again while it runs hidden
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool { show(); return false }

    func show() {
        if window == nil {
            let w = Window(contentRect: NSRect(x: 0, y: 0, width: 260, height: 90), styleMask: [.titled, .closable], backing: .buffered, defer: false)
            w.title = "RevScroll"
            w.isReleasedWhenClosed = false
            w.delegate = self
            run.frame = NSRect(x: 24, y: 48, width: 220, height: 22)
            login.frame = NSRect(x: 24, y: 20, width: 220, height: 22)
            (run.target, run.action) = (self, #selector(toggleRun))
            (login.target, login.action) = (self, #selector(toggleLogin))
            w.contentView?.addSubview(run)
            w.contentView?.addSubview(login)
            w.center()
            window = w
        }
        refresh()
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func refresh() {
        run.state = tap != nil || waiting != nil ? .on : .off
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off  // the system is the source of truth
    }

    func setRunning(_ on: Bool) {
        waiting?.invalidate()
        waiting = nil
        if !on { stopTap() }
        else if tap == nil {
            if AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary) {
                startTap()
            } else {
                print("waiting for Accessibility permission")
                waiting = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [unowned self] _ in
                    if AXIsProcessTrusted() { waiting?.invalidate(); waiting = nil; startTap(); refresh() }
                }
            }
        }
        refresh()
    }

    @objc func toggleRun() { setRunning(run.state == .on) }

    @objc func toggleLogin() {
        do {
            if login.state == .on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSAlert(error: error).runModal()
        }
        refresh()
    }

    // hidden but running, or gone altogether if Run isn't ticked
    func windowWillClose(_ note: Notification) {
        if tap == nil && waiting == nil { NSApp.terminate(nil) } else { NSApp.hide(nil) }
    }
}

setbuf(stdout, nil)
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = App()
app.delegate = delegate
app.run()
