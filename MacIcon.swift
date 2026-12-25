import Cocoa
let args = CommandLine.arguments
let original = NSImage(contentsOfFile: args[1])!
for size in [16,32,128,256,512] {
    for scale in [1,2] {
        let n = size * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil, pixelsWide:n, pixelsHigh:n, bitsPerSample:8, samplesPerPixel:4, hasAlpha:true, isPlanar:false, colorSpaceName:.deviceRGB, bytesPerRow:0, bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:bitmap)
        NSGraphicsContext.current?.imageInterpolation = .high
        let pad = (Double(n) * 0.09).rounded()
        let box = NSRect(x:0,y:0,width:n,height:n).insetBy(dx:pad,dy:pad)
        let r = box.width * 0.225
        NSBezierPath(roundedRect:box,xRadius:r,yRadius:r).addClip()
        original.draw(in:box)
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 2 ? "@2x" : ""
        let name = "icon_\(size)x\(size)\(suffix).png"
        try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:args[2]).appendingPathComponent(name))
    }
}
