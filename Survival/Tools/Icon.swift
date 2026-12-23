import Cocoa

// Draw in a 1024-point square, with the origin at the top left.
func ink(_ rgb:Int)->NSColor {
    NSColor(srgbRed:CGFloat(rgb>>16)/255, green:CGFloat(rgb>>8&255)/255, blue:CGFloat(rgb&255)/255, alpha:1)
}
func rect(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ radius:CGFloat,_ rgb:Int){
    ink(rgb).setFill()
    NSBezierPath(roundedRect:NSMakeRect(x,y,w,h),xRadius:radius,yRadius:radius).fill()
}
func drawZombie(){
    let dark=0x102338
    rect(100,100,824,824,185,dark)
    rect(121,121,782,755,170,0x297e95)
    rect(208,253,608,540,22,dark)
    rect(233,229,558,493,8,0x71b843)
    rect(233,229,558,62,0,0xade860)
    rect(233,291,66,431,0,0x91d44b)
    for x:CGFloat in [314,574] {
        rect(x,417,136,100,0,dark)
        rect(x+26,445,84,46,0,0xffd05a)
    }
    rect(393,595,238,80,0,dark)
    rect(431,595,43,36,0,0xfff3ca)
    rect(550,595,43,36,0,0xfff3ca)
    rect(622,315,88,48,0,0x55963b)
    rect(710,363,42,42,0,0x55963b)
}
let folder=URL(fileURLWithPath:CommandLine.arguments[1])
for size in [16,32,128,256,512] {
    for scale in [1,2] {
        let n=size*scale
        let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:bitmap)!
        let ctx=NSGraphicsContext.current!.cgContext
        ctx.translateBy(x:0,y:CGFloat(n));ctx.scaleBy(x:CGFloat(n)/1024,y:-CGFloat(n)/1024)
        drawZombie()
        NSGraphicsContext.restoreGraphicsState()
        let name="icon_\(size)x\(size)"+(scale==2 ? "@2x":"")+".png"
        try bitmap.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent(name))
    }
}
