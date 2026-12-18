import AppKit

@main struct BubbleTests {
    static func main() {
        _ = NSApplication.shared
        let bubble = SelectionBubble(submit:{_ in fatalError()},error:{_ in fatalError()})
        precondition(bubble.panel.styleMask.contains(.nonactivatingPanel))
        precondition(bubble.button.attributedTitle.string == "说人话")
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
        print("PASS native selection button, drag, double click, screen edges")
    }
}
