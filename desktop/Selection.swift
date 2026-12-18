import AppKit

final class SelectionButton: NSButton {
    private let symbol = NSImage(systemSymbolName:"text.bubble",accessibilityDescription:nil)?
        .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize:13,weight:.medium)
            .applying(.init(paletteColors:[.white])))

    override func draw(_ dirtyRect:NSRect) {
        let title = attributedTitle
        let size = title.size()
        let icon = symbol?.size ?? .zero
        let gap:CGFloat = symbol == nil ? 0 : 6
        let left = bounds.midX - (icon.width + gap + size.width) / 2
        let fill = NSColor(srgbRed:0.08,green:0.29,blue:0.79,alpha:1)
        (isHighlighted ? fill.shadow(withLevel:0.2) ?? fill : fill).setFill()
        NSBezierPath(roundedRect:bounds,xRadius:12,yRadius:12).fill()
        symbol?.draw(in:NSRect(x:left,y:bounds.midY-icon.height/2,width:icon.width,height:icon.height),
                     from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:nil)
        title.draw(at:NSPoint(x:left+icon.width+gap,y:bounds.midY-size.height/2))
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class SelectionBubble: NSObject {
    let panel = NSPanel(contentRect: NSRect(x:0,y:0,width:100,height:34),
                        styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
    let button = SelectionButton()
    private var monitor: Any?
    private var keys: Any?
    var monitoring: Bool { monitor != nil }
    private var timer: Timer?
    private var origin: NSPoint?
    private var pid: pid_t?
    private var enabled = !UserDefaults.standard.bool(forKey:"hideCodexButton")
    private let submit: (String)->Void
    private let error: (String)->Void

    init(submit:@escaping (String)->Void,error:@escaping (String)->Void) {
        self.submit = submit
        self.error = error
        super.init()
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.transient]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        button.frame = panel.contentView!.bounds
        button.isBordered = false
        button.attributedTitle = NSAttributedString(string:"说人话",attributes:[
            .foregroundColor:NSColor.white,.font:NSFont.systemFont(ofSize:14,weight:.semibold)])
        button.target = self
        button.action = #selector(clicked)
        button.toolTip = "将选中文字发给当前模型解释。无法直接读取时会复制选区。"
        panel.contentView?.addSubview(button)
    }

    func startPlugin() {
        enabled = true
        update()
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(switched(_:)),
            name:NSWorkspace.didActivateApplicationNotification,object:nil)
    }
    func install(_ menu:NSMenu) {
        let item = menu.insertItem(withTitle:"Codex 划词按钮",action:#selector(toggle(_:)),keyEquivalent:"",at:1)
        item.target = self
        item.state = enabled ? .on : .off
        update()
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(switched(_:)),
            name:NSWorkspace.didActivateApplicationNotification,object:nil)
    }
    @objc private func switched(_ note:Notification) { hide() }
    @objc private func toggle(_ item:NSMenuItem) {
        enabled.toggle()
        item.state = enabled ? .on : .off
        UserDefaults.standard.set(!enabled,forKey:"hideCodexButton")
        update()
    }
    private func update() {
        hide()
        if let monitor { NSEvent.removeMonitor(monitor); self.monitor = nil }
        if let keys { NSEvent.removeMonitor(keys); self.keys = nil }
        guard enabled else { return }
        keys = NSEvent.addGlobalMonitorForEvents(matching:.keyDown) { [weak self] _ in
            if self?.pid != nil { self?.hide() }
        }
        monitor = NSEvent.addGlobalMonitorForEvents(matching:[.leftMouseDown,.leftMouseUp,.rightMouseDown,.scrollWheel]) { [weak self] e in
            self?.handle(e)
        }
    }
    private func hide() {
        timer?.invalidate()
        origin = nil
        pid = nil
        panel.orderOut(nil)
    }
    static func triggered(_ a:NSPoint,_ b:NSPoint,_ clicks:Int)->Bool {
        clicks >= 2 || hypot(a.x-b.x,a.y-b.y) >= 5
    }
    static func position(_ point:NSPoint,_ screen:NSRect,_ size:NSSize)->NSPoint {
        let x = min(max(screen.minX+5,point.x+10),screen.maxX-size.width-5)
        let y = point.y-size.height-14
        return NSPoint(x:x,y:y < screen.minY+5 ? point.y+44 : y)
    }
    private func handle(_ event:NSEvent) {
        guard let host = NSWorkspace.shared.frontmostApplication,host.bundleIdentifier == "com.openai.codex" else {
            if pid != nil || origin != nil { hide() }
            return
        }
        gesture(event.type,point:NSEvent.mouseLocation,clicks:event.type == .leftMouseUp ? event.clickCount : 0,target:host.processIdentifier)
    }
    func gesture(_ type:NSEvent.EventType,point:NSPoint,clicks:Int,target:pid_t) {
        switch type {
        case .leftMouseDown:
            hide()
            origin = point
        case .leftMouseUp:
            defer { origin = nil }
            guard let start = origin, Self.triggered(start,point,clicks),
                  let screen = NSScreen.screens.first(where:{$0.frame.contains(point)}) else { return }
            pid = target
            panel.setFrameOrigin(Self.position(point,screen.visibleFrame,panel.frame.size))
            panel.orderFrontRegardless()
            timer = Timer.scheduledTimer(withTimeInterval:9,repeats:false) { [weak self] _ in self?.hide() }
        default:
            if pid != nil || origin != nil { hide() }
        }
    }
    @objc private func clicked() {
        guard let target = pid, NSWorkspace.shared.frontmostApplication?.processIdentifier == target else { hide(); return }
        hide()
        guard AXIsProcessTrusted() else {
            error("请在系统设置 → 隐私与安全性 → 辅助功能中允许 \(ProcessInfo.processInfo.processName)，然后重新划词。")
            let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            _ = AXIsProcessTrustedWithOptions([key:true] as CFDictionary)
            return
        }
        let host = AXUIElementCreateApplication(target)
        AXUIElementSetMessagingTimeout(host,0.3)
        var focus:CFTypeRef?, value:CFTypeRef?
        if AXUIElementCopyAttributeValue(host,kAXFocusedUIElementAttribute as CFString,&focus) == .success,
           let focus, CFGetTypeID(focus) == AXUIElementGetTypeID() {
            let element = focus as! AXUIElement
            AXUIElementSetMessagingTimeout(element,0.3)
            AXUIElementCopyAttributeValue(element,kAXSubroleAttribute as CFString,&value)
            if value as? String == "AXSecureTextField" { error("无法读取密码框。"); return }
            value = nil
            if AXUIElementCopyAttributeValue(element,kAXSelectedTextAttribute as CFString,&value) == .success,
               let text = value as? String, !text.isEmpty { submit(text); return }
        }
        // Electron may expose no AX selection. Only copy after a deliberate click.
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == target else { return }
        let board = NSPasteboard.general
        let previous = board.changeCount
        for down in [true,false] {
            let event = CGEvent(keyboardEventSource:nil,virtualKey:8,keyDown:down)
            event?.flags = .maskCommand
            event?.postToPid(target)
        }
        DispatchQueue.main.asyncAfter(deadline:.now()+0.25) { [weak self] in
            guard NSWorkspace.shared.frontmostApplication?.processIdentifier == target else { return }
            guard board.changeCount != previous, let text = board.string(forType:.string) else {
                self?.error("没有读到 Codex 选区，请重新选择一段文字。"); return
            }
            self?.submit(text)
        }
    }
}
