import AppKit

@main struct BubbleTests {
    static func main() {
        _ = NSApplication.shared
        let bubble = SelectionBubble(submit:{_ in fatalError()},error:{_ in fatalError()})
        precondition(bubble.panel.styleMask.contains(.nonactivatingPanel))
        precondition(bubble.button.attributedTitle.string == "说人话")
        let button = bubble.button
        let bitmap = button.bitmapImageRepForCachingDisplay(in:button.bounds)!
        button.cacheDisplay(in:button.bounds,to:bitmap)
        try! bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/bubble.png"))
        // Measure the rendered foreground, including the symbol's internal padding.
        let scale = CGFloat(bitmap.pixelsWide)/button.bounds.width
        let ink = (0..<bitmap.pixelsWide).filter { x in
            (0..<bitmap.pixelsHigh).contains { y in
                guard let c = bitmap.colorAt(x:x,y:y)?.usingColorSpace(.sRGB) else { return false }
                return c.alphaComponent > 0.5 && c.redComponent > 0.7
            }
        }
        let left = CGFloat(ink.first!)/scale
        let right = CGFloat(bitmap.pixelsWide-1-ink.last!)/scale
        let gap = CGFloat(zip(ink,ink.dropFirst()).map { $1-$0-1 }.max()!)/scale
        print("Rendered padding and icon gap (pt)",left,right,gap)
        precondition(abs(left-right) <= 2 && left >= 12 && (4...10).contains(gap))
        precondition(bubble.button.acceptsFirstMouse(for:nil))
        precondition(!SelectionBubble.triggered(.zero,NSPoint(x:2,y:1),1))
        precondition(SelectionBubble.triggered(.zero,.zero,2))
        precondition(SelectionBubble.triggered(.zero,NSPoint(x:45,y:0),1))
        for screen in [NSRect(x:0,y:75,width:1440,height:800),NSRect(x:-1200,y:-200,width:1200,height:900)] {
            for point in [NSPoint(x:screen.minX,y:screen.minY),NSPoint(x:screen.maxX,y:screen.maxY)] {
                let size = bubble.panel.frame.size
                let frame = NSRect(origin:SelectionBubble.position(point,screen,size),size:size)
                precondition(screen.contains(frame))
            }
        }
        let pt = NSPoint(x:NSScreen.main!.visibleFrame.midX,y:NSScreen.main!.visibleFrame.midY)
        bubble.gesture(.leftMouseDown,point:pt,clicks:1,target:-1)
        bubble.gesture(.leftMouseUp,point:pt,clicks:1,target:-1)
        precondition(!bubble.panel.isVisible)
        bubble.gesture(.leftMouseDown,point:pt,clicks:1,target:-1)
        bubble.gesture(.leftMouseUp,point:NSPoint(x:pt.x+80,y:pt.y),clicks:1,target:-1)
        precondition(bubble.panel.isVisible)
        bubble.button.performClick(nil)
        precondition(!bubble.panel.isVisible) // stale target rejected
        bubble.gesture(.leftMouseDown,point:pt,clicks:2,target:-1)
        bubble.gesture(.leftMouseUp,point:pt,clicks:2,target:-1)
        precondition(bubble.panel.isVisible)
        bubble.gesture(.scrollWheel,point:pt,clicks:0,target:-1)
        precondition(!bubble.panel.isVisible)
        print("PASS native selection button, drag, double click, screen edges")
    }
}
