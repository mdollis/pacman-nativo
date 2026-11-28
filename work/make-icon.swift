import AppKit
let directory=CommandLine.arguments[1]
try! FileManager.default.createDirectory(atPath:directory,withIntermediateDirectories:true)
for s in [16,32,128,256,512] {for scale in [1,2] {
let n=s*scale
let image=NSImage(size:NSSize(width:n,height:n))
image.lockFocus()
NSColor(calibratedRed:0.015,green:0.025,blue:0.06,alpha:1).setFill()
NSBezierPath(roundedRect:NSRect(x:0,y:0,width:n,height:n),xRadius:CGFloat(n)*0.22,yRadius:CGFloat(n)*0.22).fill()
let c=NSPoint(x:CGFloat(n)*0.47,y:CGFloat(n)*0.5),p=NSBezierPath()
p.move(to:c);p.appendArc(withCenter:c,radius:CGFloat(n)*0.33,startAngle:34,endAngle:326,clockwise:false);p.close()
NSColor(calibratedRed:1,green:0.86,blue:0.12,alpha:1).setFill();p.fill()
NSBezierPath(ovalIn:NSRect(x:CGFloat(n)*0.79,y:CGFloat(n)*0.46,width:CGFloat(n)*0.08,height:CGFloat(n)*0.08)).fill()
image.unlockFocus()
let data=NSBitmapImageRep(data:image.tiffRepresentation!)!.representation(using:.png,properties:[:])!
try! data.write(to:URL(fileURLWithPath:"\(directory)/icon_\(s)x\(s)\(scale==2 ? "@2x" : "").png"))
}}
