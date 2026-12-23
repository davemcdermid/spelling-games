import Cocoa

// Draw in a 1024-point square, with the origin at the top left.
func ink(_ rgb:Int)->NSColor {
    NSColor(srgbRed:CGFloat(rgb>>16)/255, green:CGFloat(rgb>>8&255)/255, blue:CGFloat(rgb&255)/255, alpha:1)
}
func rect(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ radius:CGFloat,_ rgb:Int){
    ink(rgb).setFill()
    NSBezierPath(roundedRect:NSMakeRect(x,y,w,h),xRadius:radius,yRadius:radius).fill()
}
func shape(_ rgb:Int,_ points:[CGFloat]){
    let p=NSBezierPath()
    p.move(to:NSPoint(x:points[0],y:points[1]))
    for i in stride(from:2,to:points.count,by:2){p.line(to:NSPoint(x:points[i],y:points[i+1]))}
    p.close();ink(rgb).setFill();p.fill()
}
func drawFox(){
    let tile=NSBezierPath(roundedRect:NSMakeRect(100,100,824,824),xRadius:185,yRadius:185)
    ink(0x102351).setFill();tile.fill()
    NSGradient(starting:ink(0x52edeb),ending:ink(0x183a99))!.draw(in:NSBezierPath(roundedRect:NSMakeRect(100,100,824,798),xRadius:185,yRadius:185),angle:90)
    let dark=0x201d38
    for x:CGFloat in [228,622] {
        rect(x,210,174,235,22,dark)
        rect(x+31,256,112,150,8,0xff8659)
        rect(x+61,290,52,113,4,0xc04438)
    }
    shape(0x163576,[194,486,830,486,830,755,620,844,404,844,194,755])
    shape(0xb74118,[194,433,830,433,830,720,620,808,404,808,194,720])
    shape(0xffba37,[194,433,277,353,747,353,830,433])
    shape(0xff7815,[194,433,830,433,830,684,620,771,404,771,194,684])
    shape(0xff9320,[194,433,512,433,512,770,404,770,194,684])
    shape(0xffda9b,[194,607,830,607,830,720,620,808,404,808,194,720])
    shape(0xfff4d9,[194,607,312,607,312,647,712,647,712,607,830,607,830,682,620,770,404,770,194,682])
    for x:CGFloat in [320,626] {
        rect(x,490,78,114,10,dark)
        rect(x+10,501,30,32,4,0xffffff)
    }
    rect(407,643,210,106,16,0xf4bd79)
    rect(407,616,210,106,16,0xfff9e9)
    rect(448,600,128,76,13,dark)
    rect(464,611,65,14,6,0x585272)
    shape(0xfff698,[512,148,535,209,594,231,535,254,512,315,489,254,430,231,489,209])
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
        drawFox()
        NSGraphicsContext.restoreGraphicsState()
        let name="icon_\(size)x\(size)"+(scale==2 ? "@2x":"")+".png"
        try bitmap.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent(name))
    }
}
