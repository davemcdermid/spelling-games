#if os(iOS)
import UIKit
#else
import Cocoa
#endif
import MetalKit

func color(_ c:Int)->NSColor {
    NSColor(red:CGFloat(c >> 16)/255,green:CGFloat(c >> 8 & 255)/255,blue:CGFloat(c & 255)/255,alpha:1)
}
struct World {
    var vertices = [SIMD4<Float>]()
    mutating func quad(_ c:Int,_ x:Float,_ y:Float,_ w:Float,_ h:Float,_ dx:Float=0,_ dy:Float=0) {
        func v(_ a:Float,_ b:Float)->SIMD4<Float> { SIMD4(a,b,Float(c),1) }
        let a=v(x,y),b=v(x+w,y+dy),d=v(x+dx,y+h),e=v(x+w+dx,y+h+dy)
        vertices += [a,b,d,b,e,d]
    }
    mutating func block(_ x:Float,_ y:Float,_ w:Float,_ h:Float,_ d:Float,_ front:Int,_ top:Int,_ side:Int) {
        quad(top,x,y,w,-d,d)
        quad(side,x+w,y,d,h,0,-d)
        quad(front,x,y,w,h)
    }
    init(_ n:Int,_ fur:Int=0xff641c) {
        for i in 0..<100 { quad((61+i)<<16 | (162+i/2)<<8 | 245,0,Float(i*4),1000,4) }
        for (x,y) in [(30,122),(305,174),(650,101),(901,150),(495,131)] {
            for j in 0..<4 { quad(0xd5f7ff,Float(x+j*22),Float(y-[0,16,9,0][j]),25,Float([13,29,22,13][j])) }
        }
        for i in 0..<25 {
            let h=Float((i*37)%94)
            block(Float(i*42),302-h,42,180,13,0x79c7e7,0xb3eafa,0x60b8de)
        }
        for start:Float in [40,715] {
            for i in 0..<5 {
                let x=start+Float(i*41)
                block(x,260,41,Float([51,86,109,74,44][i]),42, i%2==0 ? 0x885450:0x995f50,0x83df57,0x633f52)
                block(x,252,41,16,42,0x43ab56,0x99eb59,0x237859)
                quad(0x704552,x+9,285,15,10)
            }
            let t=start+45
            block(t,155,23,75,10,0x864937,0xba7844,0x563749)
            for i in 0..<3 {
                block(t-34+Float(i*10),157-Float(i*25),90-Float(i*20),30,18,0x178964+i*0x102109,0x86ed68,0x116263)
            }
        }
        for i in 0..<n {
            let x=259+Float(i*94)
            block(x,238,90,22,24,0xbb6836,0xffd476,0x834238)
            for j in 1...3 { quad(0xdc913e,x+Float(j*22),238,2,-24,24) }
        }
        // Gold-bound chest
        block(858,191,65,51,13,0xa35932,0xffb632,0x713443)
        quad(0x502c42,858,209,65,6)
        for x:Float in [863,908] { quad(0xffbd32,x,191,9,51) }
        quad(0xffeb71,883,205,16,17)
        if n==5 {
            for i in 0..<65 { quad([0xffdf49,0xff5276,0xffffff][i%3],Float(550+i*131%440),Float(80+i*83%225),6,9) }
        }
        // Fox
        let x=Float(197+n*94)
        block(x-27,211,29,16,5,fur,fur,0xb84a26)
        quad(0xfff3dd,x-30,209,11,18)
        block(x,195,36,33,8,fur,fur,0xa53828)
        for j:Float in [0,25] { quad(0x392638,x+j,222,11,12); quad(0x392638,x+j*1.7-4,144,13,21) }
        block(x-5,162,54,43,7,fur,fur,0xd84a21)
        quad(0xfff6df,x-5,190,54,15)
        for j:Float in [8,36] { quad(0x291e34,x+j,175,6,10) }
        quad(0x291e34,x+21,188,10,6)
    }
}
#if os(macOS)
class Landscape:NSView {
    override var isFlipped:Bool { true }
    var world=World(0)
    override func draw(_ rect:NSRect) {
        for i in stride(from:0,to:world.vertices.count,by:6) {
            let p=NSBezierPath()
            for j in [0,1,4,2] {
                let v=world.vertices[i+j], pt=NSPoint(x:CGFloat(v.x),y:CGFloat(v.y))
                if j==0 { p.move(to:pt) } else { p.line(to:pt) }
            }
            color(Int(world.vertices[i].z)).setFill(); p.fill()
        }
    }
}
#endif
import SceneKit
#if os(iOS)
typealias SceneScalar = Float
#else
typealias SceneScalar = CGFloat
#endif

class Islands:SCNView {
    let stage=SCNScene(), pivot=SCNNode(), fox=SCNNode(), lid=SCNNode(), prize=SCNNode()
    var spans=[SCNNode]()
    var wearing = -1
    func wear(_ skin:Int){
        guard wearing != skin else {return}
        wearing=skin
        fox.enumerateChildNodes {node,_ in
            if node.name=="fur" {node.geometry?.firstMaterial?.diffuse.contents=color(skins[skin].fur)}
        }
    }
    var progress=0
    var yaw:CGFloat = -0.14, pitch:CGFloat = -0.33
    func orbit(_ dx:CGFloat,_ dy:CGFloat){
        yaw=min(0.44,max(-0.44,yaw+dx*0.005))
        pitch=min(-0.14,max(-0.49,pitch-dy*0.005))
        pivot.eulerAngles=SCNVector3(pitch,yaw,0)
    }
    @discardableResult func cube(_ parent:SCNNode,_ x:CGFloat,_ y:CGFloat,_ z:CGFloat,_ w:CGFloat,_ h:CGFloat,_ d:CGFloat,_ tint:Int)->SCNNode {
        let mesh=SCNBox(width:w,height:h,length:d,chamferRadius:min(0.025,min(w,h,d)/6))
        mesh.chamferSegmentCount=1
        let mat=SCNMaterial()
        mat.diffuse.contents=color(tint);mat.lightingModel = .lambert
        mesh.materials=[mat]
        let node=SCNNode(geometry:mesh)
        if tint==0xff641c {node.name="fur"}
        if let i=[0x77cf40,0x8dda48,0x087557,0x109e60,0x52c951].firstIndex(of:tint){node.name=String(i)}
        node.position=SCNVector3(x,y,z);parent.addChildNode(node)
        return node
    }
    func build(){
        scene=stage; preferredFramesPerSecond=60; antialiasingMode = .multisampling4X
        let root=stage.rootNode
        root.addChildNode(pivot);pivot.position.y=0.52;orbit(0,0)
        let cam=SCNNode(), lens=SCNCamera()
        cam.camera=lens;lens.usesOrthographicProjection=true;lens.projectionDirection = .horizontal
        lens.orthographicScale=11.5;cam.position.z=35;pivot.addChildNode(cam);pointOfView=cam
        let light=SCNNode(), sun=SCNLight()
        light.light=sun;sun.type = .directional;sun.intensity=1050
        light.eulerAngles=SCNVector3(-0.95,-0.55,0);root.addChildNode(light)
        let ambient=SCNNode();ambient.light=SCNLight();ambient.light?.type = .ambient
        ambient.light?.intensity=540;ambient.light?.color=color(0xe1eaff);root.addChildNode(ambient)
        for i in -5...5 {
            let puff=SCNNode();root.addChildNode(puff)
            puff.position=SCNVector3(CGFloat(i)*3.6,CGFloat((i+6)*7%5)-3.1,-8)
            cube(puff,0,0,0,2.4,0.33,0.85,0xffffff)
            cube(puff,-0.2,0.29,0,1.1,0.38,0.74,0xffffff)
            let drift=SCNAction.moveBy(x:1.7,y:0,z:0,duration:Double(7+i))
            puff.runAction(.repeatForever(.sequence([drift,drift.reversed()])))
        }
        for side:CGFloat in [-1,1] {
            let island=SCNNode();root.addChildNode(island);island.position.x=SceneScalar(side*7.5)
            for i in -2...2 {
                for k in -2...2 where abs(i)+abs(k)<4 {
                    let x=CGFloat(i),z=CGFloat(k), h=3.1-0.53*(abs(x)+abs(z))
                    cube(island,x,-0.36-h/2,z,1,h,1,(i+k)%2==0 ? 0x8b5344:0xa96a48)
                    cube(island,x,-0.18,z,1,0.36,1,(i+k)%2==0 ? 0x77cf40:0x8dda48)
                    if k==2 {cube(island,x,-0.87,z+0.5,0.38,0.32,0.1,0x644053)}
                }
            }
            for (x,z,s):(CGFloat,CGFloat,CGFloat) in [(1.2,-1.2,1),(-0.6,-1.8,0.65)] {
                let tree=SCNNode();island.addChildNode(tree);tree.position=SCNVector3(side*x,0,z)
                tree.scale=SCNVector3(s,s,s)
                cube(tree,0,0.7,0,0.42,1.4,0.42,0x824635)
                for j in 0...2 {
                    let w=1.9-CGFloat(j)*0.5
                    cube(tree,0,1.4+CGFloat(j)*0.59,0,w,0.72,w,[0x087557,0x109e60,0x52c951][j])
                }
            }
            for i in 0..<5 {
                let x=side*(CGFloat(i)*0.26-0.64), z=1.6+CGFloat(i%2)*0.35
                cube(island,x,0.15,z,0.07,0.3,0.07,0x236539)
                cube(island,x,0.34,z,0.19,0.19,0.19,i%2==0 ? 0xff5484:0xffdf34)
            }
        }
        for i in 0..<5 {
            let span=SCNNode();root.addChildNode(span);span.position.x=SceneScalar(i*2-4)
            spans.append(span);span.isHidden=true
            for j in 0..<4 {cube(span,CGFloat(j)*0.5-0.75,-0.12,0,0.47,0.24,1.85,j%2==0 ? 0xffc253:0xe48c35)}
            for z:CGFloat in [-0.72,0.72] {cube(span,0,-0.31,z,2,0.21,0.19,0x763f36)}
        }
        let chest=SCNNode();root.addChildNode(chest);chest.position=SCNVector3(8,0,0.55)
        chest.eulerAngles.y = -0.32
        cube(chest,0,0.45,0,1.8,0.9,1.16,0x9e4721)
        chest.addChildNode(lid);lid.position=SCNVector3(0,0.91,-0.58)
        cube(lid,0,0.21,0.58,1.8,0.42,1.16,0xb35422)
        for x:CGFloat in [-0.69,0.69] {
            cube(chest,x,0.45,0,0.17,0.92,1.21,0xffbf28)
            cube(lid,x,0.21,0.58,0.17,0.45,1.21,0xffbf28)
        }
        cube(chest,0,0.78,0.62,0.32,0.34,0.12,0xffdf46)
        chest.addChildNode(prize);prize.position.y=1.65;prize.isHidden=true
        let gem=cube(prize,0,0,0,0.66,0.66,0.66,0x13ffd9)
        gem.eulerAngles=SCNVector3(0.78,0,0.78)
        prize.runAction(.repeatForever(.rotateBy(x:0,y:6.28,z:0,duration:2)))
        root.addChildNode(fox);fox.position.x = -6;fox.eulerAngles.y=0.47
        let orange=0xff641c, black=0x251933
        cube(fox,0,0.65,0,0.88,0.88,0.82,orange)
        cube(fox,0,0.67,0.42,0.51,0.61,0.06,0xffedcf)
        cube(fox,0,1.48,0,1.38,0.92,1,orange)
        cube(fox,0,1.17,0.46,1.36,0.3,0.17,0xffefd6)
        cube(fox,0,1.32,0.59,0.25,0.17,0.18,black)
        for s:CGFloat in [-1,1] {
            cube(fox,s*0.34,1.56,0.51,0.14,0.22,0.06,black)
            cube(fox,s*0.52,2.06,0,0.33,0.42,0.42,black)
            cube(fox,s*0.52,2.01,0.21,0.22,0.26,0.06,0xff956a)
            cube(fox,s*0.26,0.15,0,0.3,0.3,0.58,black)
        }
        let tail=SCNNode();fox.addChildNode(tail);tail.position=SCNVector3(-0.22,0.4,-0.25)
        cube(tail,-0.49,0,0,0.98,0.4,0.41,orange)
        cube(tail,-1.12,0,0,0.34,0.41,0.42,0xffefd6)
        let wag=SCNAction.rotateBy(x:0,y:0.25,z:-0.4,duration:0.64)
        tail.runAction(.repeatForever(.sequence([wag,wag.reversed()])))
    }
    func advance(_ n:Int){
        guard n != progress else {return}
        progress=n
        for (i,span) in spans.enumerated(){
            span.isHidden=i>=n
            if i==n-1 {span.position.y = -2;span.runAction(.moveBy(x:0,y:2,z:0,duration:0.22))}
        }
        fox.removeAllActions();lid.removeAllActions();prize.removeAction(forKey:"reveal")
        prize.isHidden=true;lid.eulerAngles.x=0
        if n==0 {fox.position=SCNVector3(-6,0,0);return}
        let x=CGFloat(n*2-6)+(n==5 ? 1.85:0)
        fox.runAction(.sequence([.move(to:SCNVector3((CGFloat(fox.position.x)+x)/2,1,0),duration:0.25),.move(to:SCNVector3(x,0,0),duration:0.25)]))
        if n==5 {
            lid.runAction(.sequence([.wait(duration:0.48),.rotateBy(x:-1.85,y:0,z:0,duration:0.36)]))
            prize.runAction(.sequence([.wait(duration:0.82),.unhide()]),forKey:"reveal")
        }
    }
}

extension Islands {
    func region(_ level:Int){
        let index=(level-1)%4
        guard stage.rootNode.name != String(index) else {return}
        stage.rootNode.name=String(index)
        let palettes=[
            [0x77cf40,0x8dda48,0x087557,0x109e60,0x52c951,0xd2f8ff,0x3999eb],
            [0xe0faff,0xffffff,0x206eac,0x6ad5e9,0xffffff,0xf6faff,0x758ee9],
            [0xf59a28,0xffc94c,0xad3428,0xff6232,0xffbe43,0xffedb7,0xee7069],
            [0x986de0,0xbd93ff,0x453192,0x835acf,0xe189ff,0xccacff,0x352470]]
        let palette=palettes[index]
        stage.rootNode.enumerateChildNodes { node,_ in
            if let id=node.name, let i=Int(id),i<5 {
                node.geometry?.firstMaterial?.diffuse.contents=color(palette[i])
            }
        }
        #if os(iOS)
        let gradient=CAGradientLayer()
        gradient.frame=CGRect(x:0,y:0,width:32,height:512)
        gradient.colors=[color(palette[6]).cgColor,color(palette[5]).cgColor]
        stage.background.contents=UIGraphicsImageRenderer(size:gradient.bounds.size).image { gradient.render(in:$0.cgContext) }
        #else
        let image=NSImage(size:NSSize(width:32,height:512))
        image.lockFocus()
        NSGradient(starting:color(palette[5]),ending:color(palette[6]))!.draw(in:NSMakeRect(0,0,32,512),angle:90)
        image.unlockFocus();stage.background.contents=image
        #endif
    }
}
