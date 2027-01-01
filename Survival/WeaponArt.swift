#if os(macOS)
import Cocoa
#else
import Foundation
#endif
import simd

// The side-view icons and the held models share the same local geometry.
// The origin sits just above the player's firing hand.
struct WeaponArt {
    static let models=Weapon.all.indices.map{WeaponArt($0)}
    let parts:[Box]
    let tip:Float
    init(_ index:Int){
        var mesh=[Box]()
        let black=0x182235,steel=0x485a70,silver=0x93a9bc,wood=0xa65229
        let tint=Weapon.all[index].tint
        func piece(_ along:Float,_ up:Float,_ length:Float,_ height:Float,_ width:Float,_ color:Int,
                   x:Float=0,r:Float=0.018,angle:Float=0,lit:Bool=false){
            mesh.append(Box(P(x,-along),up,width,height,length,color,radius:r,material:lit ? 4:0,pitch:angle))
        }
        func tube(_ s:Float,_ h:Float,_ len:Float,_ diameter:Float,_ c:Int){
            piece(s,h,len,diameter,diameter,c,r:diameter/2)
        }
        func stock(_ color:Int){
            piece(-0.35,-0.05,0.55,0.16,0.16,color,angle:0.1)
            piece(-0.56,-0.11,0.25,0.28,0.19,color,r:0.04)
            piece(-0.69,-0.12,0.062,0.32,0.20,black)
        }
        func sight(){
            piece(0.08,0.135,0.28,0.06,0.18,black)
            piece(0.07,0.22,0.15,0.16,0.2,steel,r:0.045)
            piece(0.07,0.22,0.16,0.09,0.13,tint,lit:true)
        }
        if index != Weapon.grenadeIndex && index != Weapon.batIndex {piece(-0.035,-0.21,0.16,0.37,0.145,black,angle:-0.22)}
        switch index {
        case 0:
            tip=0.44
            piece(0.14,-0.055,0.52,0.13,0.16,black)
            piece(0.15,0.048,0.57,0.145,0.177,silver)
            piece(0.12,-0.17,0.21,0.045,0.065,steel)
            piece(0.212,-0.115,0.038,0.14,0.065,steel)
            for i in 0...3 {piece(-0.092+Float(i)*0.034,0.05,0.014,0.09,0.182,steel)}
            piece(-0.08,0.134,0.08,0.047,0.16,black)
            piece(0.37,0.14,0.04,0.055,0.046,tint,lit:true)
            piece(-0.08,-0.39,0.19,0.052,0.165,tint)
        case 1:
            tip=1.13
            stock(steel)
            tube(0.85,0.03,0.53,0.087,black)
            tube(1.06,0.03,0.14,0.13,steel)
            piece(0.12,0,0.55,0.24,0.2,steel)
            piece(0.26,-0.27,0.185,0.43,0.15,black,angle:0.22)
            piece(0.30,-0.45,0.2,0.065,0.165,tint,angle:0.22)
            piece(0.61,0.01,0.48,0.21,0.22,black)
            for i in 0..<5 {piece(0.43+Float(i)*0.09,0.024,0.048,0.19,0.23,tint)}
            sight()
        case 2:
            tip=0.98
            piece(0.16,0,0.87,0.42,0.38,0xfff1d1,r:0.12)
            piece(0.07,0.15,0.67,0.22,0.32,tint,r:0.085)
            for side:Float in [-1,1] {
                piece(0.22,0,0.44,0.16,0.06,black,x:0.186*side)
                piece(0.22,0,0.32,0.065,0.068,0xffdd44,x:0.186*side,lit:true)
                piece(0.72,0,0.45,0.26,0.26,steel,x:side*0.15,r:0.115)
                piece(0.88,0,0.2,0.32,0.32,tint,x:side*0.16,r:0.088)
            }
            tube(-0.27,0,0.17,0.34,black)
            tube(-0.36,0,0.035,0.17,0xffd240)
        case 3:
            tip=0.70
            for side:Float in [-1,1] {piece(-0.3,0,0.38,0.055,0.05,steel,x:side*0.08)}
            piece(-0.5,-0.085,0.068,0.29,0.16,black)
            piece(0.18,0,0.65,0.265,0.225,black,r:0.035)
            tube(0.58,0.015,0.24,0.145,steel)
            piece(0.32,-0.32,0.125,0.5,0.12,steel,angle:-0.12)
            piece(0.29,-0.54,0.147,0.075,0.135,tint)
            piece(0.12,0.09,0.43,0.08,0.23,tint)
            for s:Float in [-0.09,0.44] {piece(s,0.16,0.06,0.09,0.14,steel)}
        case 4:
            tip=1.35
            stock(wood)
            piece(0.08,0,0.47,0.24,0.2,steel)
            tube(0.79,0.065,1.12,0.135,black)
            tube(0.72,-0.09,0.97,0.119,steel)
            piece(0.67,-0.096,0.55,0.19,0.23,wood,r:0.063)
            for i in 0..<6 {piece(0.48+Float(i)*0.074,-0.095,0.029,0.194,0.235,0x643423,r:0.012)}
            piece(1.27,0.15,0.046,0.05,0.04,tint,lit:true)
            piece(-0.43,0.056,0.375,0.055,0.167,0xdf8a45)
        case 5:
            tip=1.7
            stock(0x446352)
            tube(1.02,0.049,1.25,0.089,steel)
            tube(1.6,0.049,0.2,0.14,black)
            piece(0.34,-0.04,1.04,0.19,0.21,0x446352)
            piece(0.22,-0.19,0.24,0.24,0.168,black)
            for s:Float in [-0.02,0.33] {piece(s,0.16,0.069,0.22,0.12,steel)}
            tube(0.18,0.29,0.85,0.16,black)
            tube(0.55,0.29,0.27,0.27,steel)
            tube(-0.19,0.29,0.21,0.228,black)
            piece(-0.3,0.29,0.026,0.166,0.166,tint,r:0.012,lit:true)
            tube(0.45,0.29,0.046,0.28,tint)
        case Weapon.batIndex:
            tip=1.5
            tube(-0.17,0,0.085,0.17,wood)
            tube(0.06,0,0.44,0.11,black)
            for i in 0..<5 {tube(Float(i)*0.075-0.09,0,0.026,0.118,steel)}
            for i in 0..<6 {tube(0.29+Float(i)*0.066,0,0.16,0.12+Float(i)*0.019,tint)}
            tube(1.055,0,0.9,0.23,tint)
            tube(1.29,0,0.065,0.238,0xd64a32)
            tube(1.38,0,0.036,0.238,wood)
        case Weapon.grenadeIndex:
            tip=0.18
            piece(0,0,0.36,0.44,0.36,tint,r:0.13)
            piece(0,0,0.37,0.055,0.37,black,r:0.025)
            piece(0,0.25,0.16,0.1,0.16,steel)
            piece(-0.06,0.32,0.31,0.05,0.1,silver)
            piece(-0.19,0.17,0.05,0.3,0.1,silver)
        default:
            tip=1.23
            tube(0.18,0,0.94,0.51,black)
            tube(-0.28,0,0.19,0.4,steel)
            tube(-0.375,0,0.04,0.245,tint)
            tube(0.72,0,0.81,0.28,tint)
            for i in 0...4 {
                let s=0.31+Float(i)*0.15
                piece(s,0,0.063,0.61,0.61,steel,r:0.03)
                piece(s,0,0.031,0.65,0.65,tint,r:0.015,lit:true)
            }
            for side:Float in [-1,1] {
                piece(1.04,0,0.38,0.16,0.14,0xe1dffe,x:0.215*side)
                piece(1.04,side*0.215,0.38,0.14,0.16,0xe1dffe)
            }
        }
        parts=mesh
    }

#if os(macOS)
    func drawIcon(in rect:NSRect){
        let start=parts.map{-$0.center.z-$0.size.z/2}.min()!
        let end=parts.map{-$0.center.z+$0.size.z/2}.max()!
        let top=parts.map{$0.center.y+$0.size.y/2}.max()!
        let bottom=parts.map{$0.center.y-$0.size.y/2}.min()!
        let scale=min(rect.width/CGFloat(end-start),rect.height/CGFloat(top-bottom))
        let ctx=NSGraphicsContext.current!.cgContext
        for b in parts {
            ctx.saveGState()
            ctx.translateBy(x:rect.midX+scale*CGFloat(-b.center.z-(start+end)/2),y:rect.midY+scale*CGFloat((top+bottom)/2-b.center.y))
            ctx.rotate(by:-CGFloat(b.style.z))
            let w=max(1,CGFloat(b.size.z)*scale),h=max(1,CGFloat(b.size.y)*scale)
            let radius=min(w,h)*0.17
            let shape=NSBezierPath(roundedRect:NSRect(x:-w/2,y:-h/2,width:w,height:h),xRadius:radius,yRadius:radius)
            let color=ink(Int(b.size.w))
            (color.blended(withFraction:0.23,of:.white) ?? color).setFill()
            shape.fill()
            ctx.restoreGState()
        }
    }
#endif
}

extension Game {
    func drawWeapon(at p:P, elevation:Float, mate:Teammate?=nil, into boxes:inout [Box]){
        let gun=mate?.gun ?? bag.gun
        let yaw=mate?.yaw ?? self.yaw, scoped=mate?.scoped ?? self.scoped
        let right=P(cos(yaw),sin(yaw)),forward=P(sin(yaw),-cos(yaw))
        if gun==Weapon.batIndex {
            drawBat(at:p,elevation:elevation,yaw:yaw,phase:mate?.batPhase ?? batPhase,into:&boxes)
            return
        }
        let model=WeaponArt.models[gun],weapon=Weapon.all[gun]
        let cooldown=mate?.cooldown ?? self.cooldown
        let held=mate?.firing ?? keys.contains(" ")
        let rapid=(mate?.powerUps ?? bag.powerUps).contains(.rapidFire)
        let age=(rapid ? weapon.delay/1.2:weapon.delay)-cooldown
        let kick:Float=held && age>=0 ? max(0,1-age/0.13):0
        let angle=yaw+(held || scoped ? 0:0.29)
        let side=P(cos(angle),sin(angle)),axis=P(sin(angle),-cos(angle))
        let hand:P=p+right*0.55+forward*0.73
        let grip:P=hand-axis*(kick*0.07)
        let base=elevation+1.47+kick*0.035
        for piece in model.parts {
            let point=grip+side*piece.center.x-axis*piece.center.z
            var b=piece
            b.center=V(point.x,base+piece.center.y,point.y,angle)
            boxes.append(b)
        }
        // Bend the free arm towards the supporting hand on longer models.
        let shoulder=p-right*0.51+forward*0.17
        let elbow=p-right*0.29+forward*0.67
        let reach:Float=gun==0 || gun==Weapon.grenadeIndex ? 0.025 : gun==3 ? 0.29:0.46
        let palm:P=grip+axis*reach-side*0.15
        func limb(_ a:P,_ b:P,_ height:Float,_ color:Int){
            let d=b-a
            boxes.append(Box((a+b)*0.5,height,0.265,0.265,length(d)+0.1,color,atan2(d.x,-d.y),radius:0.078))
        }
        limb(shoulder,elbow,elevation+1.14,Bag.shirtColor)
        limb(elbow,palm,elevation+1.17,0xffbb80)
        boxes.append(Box(palm,base-0.215,0.28,0.3,0.31,0x192744,angle,radius:0.088))
        if gun != Weapon.grenadeIndex && kick>0.53 {
            let muzzle=grip+axis*(model.tip+0.14)
            let flash=gun==6 ? weapon.tint:0xffdc40
            boxes.append(Box(muzzle,base,0.24,0.24,0.37,flash,angle,radius:0.09,material:4))
        }
    }

    // Gather by the right shoulder, sweep through centre, then raise the
    // barrel before bringing the hands back to avoid a second reverse strike.
    private func drawBat(at p:P,elevation:Float,yaw:Float,phase:Float,into boxes:inout [Box]){
        let load=smoothProgress(phase/0.15)
        let cut=smoothProgress((phase-0.15)/0.37)
        let recover=smoothProgress((phase-0.55)/0.45)
        let extend=sin(Float.pi*cut)
        let turn=0.68+0.96*load-3.18*cut+2.22*recover
        let tilt=0.84+0.24*load-1.14*extend+0.21*cut-0.45*recover
        let across:Float=0.3+0.13*load-0.86*cut+0.73*recover
        let reach:Float=0.52-0.17*load+0.51*extend+0.17*recover
        let up:Float=1.26+0.23*load-0.29*extend-0.23*recover
        let right=SIMD3<Float>(cos(yaw),0,sin(yaw))
        let forward=SIMD3<Float>(sin(yaw),0,-cos(yaw))
        let origin=SIMD3<Float>(p.x,elevation,p.y)
        let grip=origin+right*across+forward*reach+SIMD3<Float>(0,up,0)
        let angle=yaw+turn
        let axis=SIMD3<Float>(sin(angle)*cos(tilt),sin(tilt),-cos(angle)*cos(tilt))
        for var part in WeaponArt.models[Weapon.batIndex].parts {
            let centre=grip-axis*part.center.z
            part.center=V(centre,angle)
            part.style.z=tilt
            boxes.append(part)
        }
        func arm(_ a:SIMD3<Float>,_ b:SIMD3<Float>,_ width:Float,_ colour:Int){
            let mid=(a+b)*0.5,d=b-a
            let horizontal=hypot(d.x,d.z)
            boxes.append(Box(P(mid.x,mid.z),mid.y,width,length(d)+0.09,width,colour,
                             atan2(-d.x,d.z),radius:0.08,pitch:atan2(horizontal,d.y)))
        }
        for side:Float in [-1,1] {
            let shoulder=origin+right*(0.44*side)+SIMD3<Float>(0,1.34,0)
            let palm=grip+axis*(0.05+side*0.12)
            let span=palm-shoulder
            let bend=right*(side*0.6)-forward*0.3+SIMD3<Float>(0,-1,0)
            let direction=normalize(span)
            let outward=normalize(bend-direction*dot(direction,bend))
            let elbow=(shoulder+palm)*0.5+outward*sqrt(max(0.01,0.52*0.52-length_squared(span)*0.25))
            arm(shoulder,elbow,0.31,Bag.shirtColor)
            arm(elbow,palm,0.25,0xffbb80)
            boxes.append(Box(P(palm.x,palm.z),palm.y,0.27,0.27,0.245,0x192744,angle,radius:0.08,pitch:tilt))
        }
    }
}
