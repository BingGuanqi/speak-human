import AppKit
for size in [16,32,48,128,256,512] {
    for scale in [1,2] {
        let n = size*scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:bitmap)
        let t = NSAffineTransform()
        t.scale(by:CGFloat(n)/100)
        t.concat()
        let rect = NSBezierPath(roundedRect:NSRect(x:8,y:8,width:84,height:84),xRadius:19,yRadius:19)
        NSGradient(starting:NSColor(srgbRed:0.23,green:0.61,blue:0.45,alpha:1),ending:NSColor(srgbRed:0.04,green:0.29,blue:0.23,alpha:1))!.draw(in:rect,angle:-90)
        NSColor.white.setStroke()
        let lines = NSBezierPath()
        lines.lineWidth = 6
        lines.lineCapStyle = .round
        lines.lineJoinStyle = .round
        for (y,x) in [(66,72),(51,60),(36,39)] {
            lines.move(to:NSPoint(x:28,y:y))
            lines.line(to:NSPoint(x:x,y:y))
        }
        lines.line(to:NSPoint(x:48,y:27))
        lines.line(to:NSPoint(x:60,y:39))
        lines.stroke()
        let suffix = scale == 1 ? "" : "@2x"
        let data = bitmap.representation(using:.png,properties:[:])!
        if scale == 1 && [16,48,128].contains(size) {
            try data.write(to:URL(fileURLWithPath:"extension/icon\(size).png"))
        }
        if size != 48 {
            try data.write(to:URL(fileURLWithPath:"build/AppIcon.iconset/icon_\(size)x\(size)\(suffix).png"))
        }
    }
}
