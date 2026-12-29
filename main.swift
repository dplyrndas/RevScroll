// Reverses a wheel mouse's vertical scrolling; trackpads and Magic Mouse are left alone.
// Build: mkdir -p RevScroll.app/Contents/MacOS && swiftc -O main.swift -o RevScroll.app/Contents/MacOS/RevScroll
import ApplicationServices
setbuf(stdout, nil)
// Ask for Accessibility, then wait until it is granted.
_ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
if !AXIsProcessTrusted() { print("waiting for Accessibility permission") }
while !AXIsProcessTrusted() { sleep(2) }
var tap: CFMachPort!
tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .defaultTap,
    eventsOfInterest: 1 << CGEventType.scrollWheel.rawValue, callback: { _, type, event, _ in
    if type != .scrollWheel { CGEvent.tapEnable(tap: tap, enable: true) }        // macOS switched us off
    else if event.getIntegerValueField(.scrollWheelEventIsContinuous) == 0 {     // wheel mouse, not trackpad
        event.setIntegerValueField(.scrollWheelEventDeltaAxis1, value: -event.getIntegerValueField(.scrollWheelEventDeltaAxis1))
    }
    return Unmanaged.passUnretained(event)
}, userInfo: nil)
if tap == nil { print("could not create the event tap"); exit(1) }
CFRunLoopAddSource(CFRunLoopGetCurrent(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
print("running")
CFRunLoopRun()
