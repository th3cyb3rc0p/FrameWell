// Original Framewell artwork, 2026-12-15. GPL-3.0.
import AppKit

extension NSColor {
    static func fw(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat(hex >> 16 & 255)/255, green: CGFloat(hex >> 8 & 255)/255,
                blue: CGFloat(hex & 255)/255, alpha: alpha)
    }
}

enum FrameArt {
    static func render(width: Int, height: Int, drawing: () -> Void) -> CGImage {
        let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width*4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        drawing()
        NSGraphicsContext.restoreGraphicsState()
        return ctx.makeImage()!
    }

    static func marks(in rect: NSRect, width: CGFloat, length: CGFloat, radius: CGFloat, color: NSColor) {
        let p = NSBezierPath()
        p.lineCapStyle = .round
        p.lineWidth = width
        for dx: CGFloat in [-1,1] {
            for dy: CGFloat in [-1,1] {
                let x = rect.midX - dx * rect.width/2, y = rect.midY - dy * rect.height/2
                p.move(to: NSPoint(x: x+length*dx, y: y))
                p.line(to: NSPoint(x: x+radius*dx, y: y))
                p.curve(to: NSPoint(x: x, y: y+radius*dy), controlPoint1: NSPoint(x: x+radius*0.45*dx, y: y),
                        controlPoint2: NSPoint(x: x, y: y+radius*0.45*dy))
                p.line(to: NSPoint(x: x, y: y+length*dy))
            }
        }
        color.setStroke()
        p.stroke()
    }

    static func icon() -> CGImage {
        render(width: 1024, height: 1024) {
            let base = NSBezierPath(roundedRect: NSRect(x: 90,y: 96,width: 844,height: 844), xRadius: 199,yRadius: 199)
            NSGraphicsContext.saveGraphicsState()
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.30)
            shadow.shadowOffset = CGSize(width: 0,height: -14)
            shadow.shadowBlurRadius = 26
            shadow.set()
            NSColor.fw(0x101832).setFill()
            base.fill()
            NSGraphicsContext.restoreGraphicsState()
            NSGradient(colors: [.fw(0x243f58),.fw(0x111e31),.fw(0x0d1523)])?.draw(in: base, angle: -65)
            marks(in: NSRect(x: 248,y: 254,width: 528,height: 528), width: 64, length: 132, radius: 76, color: .fw(0x7df4d4))
            let lens = NSBezierPath(ovalIn: NSRect(x: 340,y: 346,width: 344,height: 344))
            NSGradient(colors: [.fw(0xffe9a5),.fw(0xff946a),.fw(0xfe565c)])?.draw(in: lens, angle: -65)
            NSColor.fw(0xfff9ec,0.85).setFill()
            NSBezierPath(ovalIn: NSRect(x: 413,y: 550,width: 64,height: 64)).fill()
        }
    }

    /// Same canvas, alternate sun position and a sailboat. No sample content
    /// is inserted in user history or read from the desktop.
    static func landscape(alternate: Bool) -> CGImage {
        render(width: 1200, height: 680) {
            func poly(_ color: Int, _ points: [CGFloat]) {
                let path = NSBezierPath()
                path.move(to: CGPoint(x: points[0],y: points[1]))
                for i in stride(from: 2, to: points.count, by: 2) {
                    path.line(to: CGPoint(x: points[i],y: points[i+1]))
                }
                path.close()
                NSColor.fw(color).setFill()
                path.fill()
            }
            NSGradient(colors: [.fw(0xffe2ac),.fw(0xfca481),.fw(0xef827a)])?.draw(in: CGRect(x: 0,y: 176,width: 1200,height: 504),angle: 90)
            let sun = CGPoint(x: alternate ? 760 : 604, y: alternate ? 472 : 413)
            for (radius, opacity): (CGFloat,CGFloat) in [(176,0.09),(141,0.13),(105,1)] {
                NSColor.fw(0xfff2be,opacity).setFill()
                NSBezierPath(ovalIn: CGRect(x: sun.x-radius,y: sun.y-radius,width: radius*2,height: radius*2)).fill()
            }
            poly(0xcf7774,[0,0,0,460,160,408,360,393,526,269,650,318,704,314,847,424,890,420,1030,500,1200,479,1200,0])
            poly(0x975e76,[0,0,0,580,117,485,221,452,248,415,300,398,381,329,450,308,590,225,773,268,1034,399,1200,421,1200,0])
            poly(0x545577,[0,0,0,476,124,388,206,364,360,232,522,201,750,207,940,317,1024,313,1200,487,1200,0])
            NSGradient(colors: [.fw(0x3b8395),.fw(0x66b1ac),.fw(0xffd69a)])?.draw(in: CGRect(x: 0,y: 0,width: 1200,height: 214),angle: 90)
            for i in 0..<40 {
                let x = CGFloat(i*283%1100), y = CGFloat(i*39%190)+16
                NSColor.fw(0xfff0c6,0.32).setFill()
                NSRect(x: x, y: y, width: CGFloat(26+i*53%123), height: 3).fill()
            }
            for i in 0..<10 {
                NSColor.fw(0xfff1ac,0.85).setFill()
                let w = CGFloat(150-i*12)
                NSRect(x: sun.x-w/2+CGFloat(i*23%32)-16, y: CGFloat(202-i*14), width: w, height: 6).fill()
            }
            func tree(_ x: CGFloat, _ y: CGFloat, _ h: CGFloat, _ color: Int) {
                for i in 0..<4 {
                    let b = y+CGFloat(i)*h*0.17, w = h*(0.24-CGFloat(i)*0.045)
                    poly(color,[x-w,b,x,b+h*0.49,x+w,b])
                }
            }
            poly(0x25495f,[0,0,0,372,151,300,288,219,449,183,512,161,0,110])
            poly(0x25495f,[1200,0,1200,354,1066,285,994,212,827,175,719,167,889,145,1200,129])
            for i in 0..<65 {
                let x = CGFloat(i)*7
                tree(x, 350-x*0.44,CGFloat(36+i*29%72)*(1-x/500),0x25495f)
                tree(1200-x, 330-x*0.4,CGFloat(29+i*23%66)*(1-x/500),0x25495f)
            }
            for side in 0...1 {
                let color = 0x102c41
                let right = side == 1
                poly(color,right ? [1200,0,830,0,974,72,1173,177,1200,187] : [0,0,507,0,238,76,0,166])
                for i in 0..<37 {
                    let dx = CGFloat(i*9)
                    tree(right ? 1200-dx : dx, max(0,114-dx*0.37),CGFloat(110+i*73%267)*(1-dx/360),color)
                }
            }
            if alternate {
                poly(0x192c47,[458,110,574,110,551,91,478,91])
                poly(0xfffbdd,[511,118,511,223,455,118])
                poly(0xff966e,[519,118,519,205,567,118])
            }
            for (x,y) in [(306,519),(392,560),(454,496)] {
                let path = NSBezierPath()
                path.move(to: CGPoint(x:x-22,y:y+7))
                path.curve(to: CGPoint(x:x,y:y-6), controlPoint1: CGPoint(x:x-12,y:y+7), controlPoint2: CGPoint(x:x-4,y:y+4))
                path.curve(to: CGPoint(x:x+22,y:y+7), controlPoint1: CGPoint(x:x+4,y:y+4), controlPoint2: CGPoint(x:x+12,y:y+7))
                path.lineWidth = 5
                path.lineCapStyle = .round
                NSColor.fw(0x613e52).setStroke()
                path.stroke()
            }
        }
    }
}

