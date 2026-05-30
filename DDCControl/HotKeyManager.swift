

import AppKit
import Carbon
import Combine

final class HotKeyManager: NSObject, ObservableObject {
    @Published private(set) var isInstalled: Bool = false

    private var hotKeyRefs: [EventHotKeyRef?] = []
    private var hotKeyHandlerInstalled = false

    private var eventTap: CFMachPort?
    private var eventTapRunLoopSource: CFRunLoopSource?
    private var globalKeyMonitor: Any?

    var onMinus: (() -> Void)?
    var onPlus: (() -> Void)?

    private let signature: OSType = OSType(0x44444343) // 'DDCC'
    private let minusID: UInt32 = 10
    private let plusID: UInt32 = 11

    func install() {
        if hotKeyHandlerInstalled { return }

        var eventSpec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                     eventKind: UInt32(kEventHotKeyPressed))

        let handler: EventHandlerUPP = { _, eventRef, userData in
            guard let eventRef, let userData else { return noErr }

            var hkID = EventHotKeyID()
            let status = GetEventParameter(
                eventRef,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hkID
            )
            if status != noErr { return noErr }

            let manager = Unmanaged<HotKeyManager>.fromOpaque(userData).takeUnretainedValue()
            guard hkID.signature == manager.signature else { return noErr }

            DispatchQueue.main.async {
                if hkID.id == manager.minusID {
                    manager.onMinus?()
                } else if hkID.id == manager.plusID {
                    manager.onPlus?()
                }
            }

            return noErr
        }

        let userData = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        InstallEventHandler(GetApplicationEventTarget(), handler, 1, &eventSpec, userData, nil)
        hotKeyHandlerInstalled = true
        isInstalled = true

        let minusHK = EventHotKeyID(signature: signature, id: minusID)
        let plusHK  = EventHotKeyID(signature: signature, id: plusID)

        var refMinus: EventHotKeyRef?
        var refPlus: EventHotKeyRef?
        RegisterEventHotKey(UInt32(kVK_F10), UInt32(optionKey), minusHK,
                            GetApplicationEventTarget(), 0, &refMinus)
        RegisterEventHotKey(UInt32(kVK_F11), UInt32(optionKey), plusHK,
                            GetApplicationEventTarget(), 0, &refPlus)
        hotKeyRefs = [refMinus, refPlus]

        installEventTapFallback()
        installGlobalKeyMonitorFallback()
    }

    func uninstall() {
        for ref in hotKeyRefs {
            if let ref { UnregisterEventHotKey(ref) }
        }
        hotKeyRefs.removeAll()
        uninstallEventTapFallback()

        if let token = globalKeyMonitor {
            NSEvent.removeMonitor(token)
            globalKeyMonitor = nil
        }

        isInstalled = false
    }

    // MARK: - Event Tap Fallback

    private func installEventTapFallback() {
        if eventTap != nil { return }

        let mask = (1 << CGEventType.keyDown.rawValue)

        let callback: CGEventTapCallBack = { _, type, cgEvent, userInfo in
            guard type == .keyDown, let userInfo else {
                return Unmanaged.passUnretained(cgEvent)
            }

            let manager = Unmanaged<HotKeyManager>.fromOpaque(userInfo).takeUnretainedValue()
            let flags = cgEvent.flags
            guard flags.contains(.maskAlternate) else {
                return Unmanaged.passUnretained(cgEvent)
            }

            let keyCode = cgEvent.getIntegerValueField(.keyboardEventKeycode)
            if keyCode == Int64(kVK_F10) {
                DispatchQueue.main.async { manager.onMinus?() }
            } else if keyCode == Int64(kVK_F11) {
                DispatchQueue.main.async { manager.onPlus?() }
            }

            return Unmanaged.passUnretained(cgEvent)
        }

        let userInfo = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: CGEventMask(mask),
            callback: callback,
            userInfo: userInfo
        ) else { return }

        eventTap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        eventTapRunLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    private func uninstallEventTapFallback() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = eventTapRunLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        eventTapRunLoopSource = nil
        eventTap = nil
    }

    // MARK: - Global Key Monitor Fallback

    private func installGlobalKeyMonitorFallback() {
        if globalKeyMonitor != nil { return }

        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self else { return }
            guard event.modifierFlags.contains(.option) else { return }

            if event.keyCode == UInt16(kVK_F10) {
                DispatchQueue.main.async { self.onMinus?() }
            } else if event.keyCode == UInt16(kVK_F11) {
                DispatchQueue.main.async { self.onPlus?() }
            }
        }
    }

    deinit {
        uninstall()
    }
}
