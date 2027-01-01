import simd

// The innermost towers always face each other across the avenue.
// Put both platforms on the rear landing, clear of the stair opening.
struct ZipLine {
    static let boarding:Float=0.7, landing:Float=0.45
    let start,end:P
    let from,to:Float
    var reversed:ZipLine {ZipLine(start:end,end:start,from:to,to:from)}
    var span:Float {length(end-start)}
    var duration:Float {hypot(span,to-from)/11}
    var lift:Float {1.25+abs(to-from)*1.6/span}
    var cableHeight:Float {lift+2.75}
}

extension Island {
    mutating func connectRoofs(){
        for west in buildings where west.center.x == Self.towerOffset-20 && west.floors>1 {
            guard let east=buildings.first(where:{$0.center==P(-west.center.x,west.center.y)}) else{continue}
            let line=ZipLine(start:west.center+P(4.8,-4.3),end:east.center+P(-4.8,-4.3),from:west.roof,to:east.roof)
            guard line.from != line.to else {continue}
            // Draw west to east, but store the ride from the higher platform.
            lines.append(line.from>line.to ? line:line.reversed)
            let h=line.cableHeight
            for end in [line,line.reversed] {
                let p=end.start,y=end.from
                blocks.append(Box(p,y+0.04,1.8,0.08,1.7,0xffbe23,material:4))
                for side:Float in [-1,1] {
                    let foot=p+P(0,side*0.94)
                    blocks.append(Box(foot,y+h/2,0.16,h,0.16,0x174760))
                    blocks.append(Box(foot,y+1,0.2,0.6,0.2,0xffbf16,material:4))
                }
                blocks.append(Box(p,y+h,0.35,0.35,2.2,0x12e2c1,material:4))
            }
            let rise=line.to-line.from
            blocks.append(Box((line.start+line.end)/2,(line.from+line.to)/2+h,
                              0.12,0.12,hypot(line.span,rise),0xffbd20,-Float.pi/2,
                              material:4,pitch:-atan2(rise,line.span)))
        }
    }
}

extension Game {
    var nearbyLine:ZipLine? {
        guard ride==nil,jumpHeight==0,verticalSpeed==0 else{return nil}
        for line in world.lines where line.from>line.to {
            if ground==line.from && length(pos-line.start)<2 {return line}
        }
        return nil
    }
    func zip(){
        guard mode == .play,let line=nearbyLine else{return}
        ride=line;rideTime=0;boardingOrigin=pos
        let heading:Float=line.end.x>line.start.x ? .pi/2 : -.pi/2
        boardingTurn=atan2(sin(heading-yaw),cos(heading-yaw))
        boardingScope=scoped ? scopePitch:nil
        scoped=false
    }
    func advanceRide(_ line:ZipLine,_ dt:Float){
        let boarding=ZipLine.boarding,landing=ZipLine.landing
        let previous=smoothProgress(rideTime/boarding)
        rideTime+=dt
        let progress=smoothProgress(rideTime/boarding)
        // Add only this frame's turn so manual aiming remains responsive.
        yaw+=boardingTurn*(progress-previous)
        let t=smoothProgress((rideTime-boarding)/line.duration)
        let finish=boarding+line.duration+landing
        let lift=progress*smoothProgress((finish-rideTime)/landing)
        let mounting=boardingOrigin+(line.start-boardingOrigin)*progress
        pos=mounting+(line.end-line.start)*t
        ground=line.from+(line.to-line.from)*t
        jumpHeight=line.lift*lift
        if rideTime>=finish {
            pos=line.end;ground=line.to;jumpHeight=0;ride=nil
        }
    }
    func drawGear(into boxes:inout [Box]){
        if let line=ride {
            let h=ground+line.cableHeight
            boxes.append(Box(pos,h,0.45,0.38,0.35,0x203452))
            let strap=h-feet-1.23
            boxes.append(Box(pos,h-strap/2,0.07,strap,0.07,0xff9c22))
        }
        guard parachute else{return}
        drawParachute(at:pos,feet:feet,yaw:yaw,canopy:bag.powerUps.canopy,into:&boxes)
    }
    func drawParachute(at pos:P,feet:Float,yaw:Float,canopy:PowerUp,into boxes:inout [Box]){
        let forward=P(sin(yaw),-cos(yaw)),right=P(cos(yaw),sin(yaw))
        // Local coordinates are right, up and back from the harness.
        typealias Joint=SIMD3<Float>
        func point(_ q:Joint)->P {pos+right*q.x-forward*q.z}
        func panel(_ at:Joint,_ w:Float,_ h:Float,_ d:Float,_ color:Int,_ round:Float=0.04,_ glow:Float=0){
            boxes.append(Box(point(at),feet+at.y,w,h,d,color,yaw,radius:round,material:glow))
        }
        func strut(_ a:Joint,_ b:Joint,_ width:Float,_ color:Int,_ glow:Float=0){
            let mid=(a+b)/2,axis=point(b)-point(a)
            boxes.append(Box(point(mid),feet+mid.y,width,width,length(b-a),color,
                             atan2(-axis.x,axis.y),radius:width*0.35,material:glow,
                             pitch:-atan2(b.y-a.y,length(axis))))
        }
        let beat=sin(time*4.6)
        let navy=0x142841,ice=0x52ffff,gold=0xffc128
        for side:Float in [-1,1] {
            let shoulder=Joint(side*0.32,1.39,0.32)
            switch canopy {
            case .swim,.highJump:
                let spring=canopy == .highJump
                for i in 0...5 where side>0 || i>0 {
                    let x=Float(i)*0.43
                    let y:Float=3.85-x*x*(spring ? 0.19:0.14)
                    let color=spring ? (i%2==0 ? 0xa6fa42:0x193e47):(i%3==0 ? 0xf2ffff:i%3==1 ? 0x17c9e8:0x1959c1)
                    let depth:Float=spring ? 2.9-0.39*x*x:2.25
                    panel(Joint(side*x,y,0),0.48,0.48,depth,color,0.19)
                    if !spring {panel(Joint(side*x,y,1.1),0.29,0.19,0.09,navy)}
                }
                for z:Float in [-0.68,0.68] {
                    strut(shoulder,Joint(side*1.72,3.23,z),0.045,navy)
                }
                if spring {
                    for h:Float in [3.67,3.95] {
                        strut(Joint(side*0.55,h-0.22,1.42),Joint(0,h,1.47),0.11,0xffffff,4)
                    }
                }
            case .rapidFire:
                // Swept delta sail with a serrated flame border.
                let nose=Joint(0,3.35,-1.45),tip=Joint(side*3.1,2.83,0.94)
                strut(nose,tip,0.13,0xffed76)
                strut(shoulder,Joint(side*1.55,3.09,-0.25),0.075,navy)
                for i in 0..<15 {
                    let t=(Float(i)+0.5)/15
                    let edge=nose+(tip-nose)*t
                    let chord:Float=2.35-2*t
                    panel(edge+Joint(0,0,chord/2),0.23,0.14,chord,i%4<2 ? 0xff5922:0xe52d21)
                    panel(edge+Joint(0,0,chord),0.22,0.146,i%2==0 ? 0.65:0.32,gold)
                }
            case .ammoRig:
                // Two rounded lobes per butterfly wing with contrasting eyespots.
                for upper in [true,false] {
                    for i in 0..<14 {
                        let t=(Float(i)+0.5)/14
                        let bulge=sqrt(4*t*(1-t))
                        let x=side*(0.25+t*(upper ? 2.25:1.72))
                        let y:Float=1.42+t*(upper ? 1.23:-0.64)+abs(x)*beat*0.13
                        let h:Float=bulge*(upper ? 1.55:0.96)
                        let q=Joint(x,y,0.43+abs(x)*0.18)
                        panel(q,0.19,h+0.12,0.16,0x542581)
                        panel(q+Joint(0,0,0.06),0.19,h,0.13,upper ? 0xce74ff:0xfa61b8)
                        if i==9 || i==10 {panel(q+Joint(0,0,0.16),0.19,h*0.38,0.09,0xffed89)}
                    }
                }
            case .sprint:
                // Extend the pilot's rocket pack into a rigid glider.
                let tip=Joint(side*2.65,1.86,0.84)
                strut(shoulder,tip,0.31,navy)
                strut(shoulder+Joint(0,0.14,0.1),tip+Joint(0,0.14,0.1),0.085,ice,4)
                panel(tip,0.15,0.74,0.87,0x128799)
                panel(tip+Joint(0,0.34,0),0.16,0.08,0.92,ice,0.04,4)
                let jet=Joint(side*1.39,1.58,0.63)
                panel(jet,0.56,0.68,0.69,0x37506a,0.17)
                panel(jet+Joint(0,-0.34,0),0.45,0.14,0.48,ice,0.06,4)
                panel(jet+Joint(0,-0.7,0),0.24,0.66+0.14*sin(time*23),0.26,ice,0.1,4)
            case .shield:
                // Fan of overlapping gilded flight feathers.
                let wrist=Joint(side*1.55,2.34+beat*0.15,0.48)
                strut(shoulder,wrist,0.31,gold)
                for i in 0..<10 {
                    let t=Float(i)/9
                    let root=shoulder+(wrist-shoulder)*t
                    let end=Joint(side*(0.84+2.23*t),0.45+2.12*t*t+beat*0.29*t,0.59+0.36*t)
                    strut(root,end,0.29,i%2==0 ? 0xffdf60:0xffab26)
                    strut(end+(root-end)*0.23,end,0.3,0xfff2bb)
                }
            case .flight:
                // Hinged dragon wings with scalloped membranes and luminous spars.
                let wrist=Joint(side*1.46,2.38+beat*0.23,0.59)
                let tip=Joint(side*2.98,1.86+beat*0.59,0.95)
                for i in 0...18 {
                    let t=Float(i)/18
                    let top=t<0.5 ? shoulder+(wrist-shoulder)*(2*t):wrist+(tip-wrist)*(2*t-1)
                    let h:Float=0.25+1.08*sin(t*Float.pi)+0.36*abs(cos(t*3*Float.pi))
                    let bottom=top+Joint(0,-h,0.24)
                    panel((top+bottom)/2,0.17,h,0.14,i%6==0 ? 0x57228e:0xa53ae5)
                    if i%6==0 {strut(top,bottom,0.09,0xff6ddc,4)}
                }
                strut(shoulder,wrist,0.14,ice,4)
                strut(wrist,tip,0.14,ice,4)
            }
        }
    }
}

enum Sewer {
    static let floor:Float = -8
    static let covers=[P(-40,-8),P(40,-8),P(40,-88),P(-40,-88)]
    static let cells=Island.cityRoads
    static func cell(_ p:P)->P {P(round(p.x/4),round(p.y/4))*4}
    static func contains(_ p:P)->Bool {cells.contains(cell(p))}
    static func clear(_ a:P,_ b:P,pad:Float=0.16)->Bool {
        let count=max(1,Int(ceil(length(b-a)/0.25)))
        for i in 0...count {
            let p=a+(b-a)*(Float(i)/Float(count))
            if !fits(p,pad) {return false}
        }
        return true
    }
    static func fits(_ p:P,_ pad:Float)->Bool {
        contains(p+P(pad,pad)) && contains(p+P(-pad,pad)) &&
        contains(p+P(pad,-pad)) && contains(p-P(pad,pad))
    }
    // One reverse search serves every pursuer until the destination cell changes.
    struct Routes {
        var goal=P.zero
        var next=[P:P]()
        mutating func waypoint(from p:P,to target:P)->P {
            let start=Sewer.cell(p),end=Sewer.cell(target)
            guard cells.contains(start) else{return target}
            if start==end {return target}
            if goal != end {
                goal=end
                next=[end:end]
                var queue=[end],i=0
                while i<queue.count {
                    let at=queue[i]
                    i+=1
                    for d in [P(4,0),P(-4,0),P(0,4),P(0,-4)] {
                        let neighbor=at+d
                        if cells.contains(neighbor) && next[neighbor]==nil {
                            next[neighbor]=at
                            queue.append(neighbor)
                        }
                    }
                }
            }
            guard let step=next[start] else{return target}
            // Reach the centre of a junction before turning into a side passage.
            return Sewer.clear(p,step,pad:0.55) ? step:start
        }
    }
    static func walk(_ start:P,_ delta:P)->P {
        var p=start
        let count=max(1,Int(ceil(length(delta)/0.2)))
        let step=delta/Float(count)
        for _ in 0..<count {
            for d in [P(step.x,0),P(0,step.y)] where d != .zero {
                let next=p+d
                if fits(next,0.55) {p=next}
            }
        }
        return p
    }
    static func addCovers(to boxes:inout [Box]){
        for c in covers {
            // Overlapping strips form a flush, round iron cover with a brass rim.
            for i in 0..<12 {
                let a=Float(i)*Float.pi/12
                boxes.append(Box(c,0.04,2.24,0.06,0.32,0xe4ac4a,a))
                boxes.append(Box(c,0.08,1.96,0.04,0.3,0x253b46,a))
            }
            for i in -3...3 {
                let z=Float(i)*0.21
                boxes.append(Box(c+P(0,z),0.11,1.64-abs(z),0.03,0.095,0x607784))
            }
            for s:Float in [-1,1] {boxes.append(Box(c+P(s*0.37,0),0.13,0.09,0.03,1.4,0xffcf58))}
        }
    }
    static let scenery:[Box] = {
        var boxes=[Box]()
        for c in cells {
            let shaft=covers.contains(c)
            let horizontal=cells.contains(c+P(4,0)) || cells.contains(c-P(4,0))
            let vertical=cells.contains(c+P(0,4)) || cells.contains(c-P(0,4))
            let junction=horizontal && vertical
            func part(_ offset:P,_ y:Float,_ w:Float,_ h:Float,_ d:Float,_ color:Int,_ a:Float=0,_ material:Float=0){
                boxes.append(Box(c+offset,floor+y,w,h,d,color,a,material:material))
            }
            part(.zero,-0.15,4,0.3,4,0x596665)
            if horizontal {part(.zero,0.01,4,0.02,1.2,0x20655e,0,2)}
            if vertical {part(.zero,0.012,1.2,0.02,4,0x20655e,0,2)}
            if !shaft {
                part(.zero,3.86,4,0.28,4,0x263945)
                part(.zero,3.64,0.94,0.12,0.22,junction ? 0xffb744:0xbaf6ed,0,4)
            } else {
                part(.zero,11,4,0.2,4,0x243240)
            }
            for n in [P(1,0),P(-1,0),P(0,1),P(0,-1)] {
                let a:Float=n.x==0 ? 0:.pi/2
                if shaft {part(n*2,7.5,4,7.1,0.18,0x384e59,a)}
                guard !cells.contains(c+n*4) else{continue}
                part(n*2,2,4,4,0.2,0x536470,a)
                part(n*1.87,0.51,4,0.85,0.12,0x273f48,a)
                part(n*1.86,1.16,4,0.085,0.11,shaft ? 0xffbb34:0x63b5ac,a)
                if !shaft {
                    part(n*1.69,2.94,4,0.29,0.3,0xa45b34,a)
                    part(n*1.69,2.94,0.14,0.39,0.4,0x20333c,a)
                    part(n*1.81,1.86,0.22,3.72,0.2,0x374751,a)
                }
            }
            if shaft {
                let side:Float=c.y == -8 ? 1:-1
                for x:Float in [-0.51,0.51] {part(P(x,side*1.55),4.5,0.12,9,0.14,0xffae32)}
                for i in 1...21 {part(P(0,side*1.55),Float(i)*0.42,1.02,0.09,0.12,0xffd474)}
                part(P(0,side*1.81),2.68,1.6,0.18,0.1,0x79ffbc,0,4)
            }
        }
        return boxes
    }()
}

struct LadderTrip {
    let descending:Bool
    var elapsed:Float=0
    mutating func advance(_ dt:Float)->Float {
        elapsed+=dt
        let progress=smoothProgress(elapsed/1.8)
        return Sewer.floor*(descending ? progress:1-progress)
    }
    var finished:Bool {elapsed>=1.8}
}

extension Game {
    var underground:Bool {ladder != nil || ground<0}
    var nearbyCover:P? {
        guard ladder==nil,ride==nil,jumpHeight==0,verticalSpeed==0,ground==0 || ground==Sewer.floor else{return nil}
        return Sewer.covers.first{length(pos-$0)<=(underground ? 1.8:1.12)}
    }
    var ladderAction:String {underground ? "Climb out":"Enter sewer"}
    func useTraversal(){
        guard mode == .play,ladder==nil else{return}
        guard let c=nearbyCover else{zip();return}
        ladder=LadderTrip(descending:ground==0)
        scoped=false
        sewerAccess=c
        pos=c
        yaw=c.y == -8 ? .pi:0
        levelView()
        if !guest && dog.following && dog.owner==0 {dog.waitOutside(at:time)}
    }
    func climbLadder(_ dt:Float){
        guard var trip=ladder else{return}
        ground=trip.advance(dt)
        if trip.finished {
            ground=trip.descending ? Sewer.floor:0
            if trip.descending {yaw+=Float.pi}
            ladder=nil
        } else {ladder=trip}
    }
}

// The bank is at zero, one unit above the water. Continue the landing
// below bank height until the swimmer's shoulders meet the surface.
struct WaterMotion {
    let exitDirection:P?
    var entryHeight:Float=0
    var elapsed:Float=0
    var duration:Float {exitDirection==nil ? 0.27:0.62}
    var progress:Float {min(1,elapsed/duration)}
    var immersion:Float {
        if exitDirection != nil {return 1-smoothProgress((progress-0.12)/0.79)}
        return progress*(1.35-0.35*progress)
    }
}

struct Splash {
    let center:P
    var age:Float=0
    static let duration:Float=0.78
    func draw(into boxes:inout [Box]){
        let t=age
        for i in 0..<32 {
            let angle=Float(i)*2.39996
            let direction=P(cos(angle),sin(angle))
            let launch=3.1+Float((i*7)%13)*0.27
            let rise=t*(launch-9*t)
            if rise<=0 {continue}
            let p=center+direction*(0.32+t*(0.86+Float(i%5)*0.38))
            let w:Float=0.055+0.038*Float(i%3)
            let h=w+0.18*abs(launch-18*t)/launch
            boxes.append(Box(p,-1+rise,w,h,w,i%3==0 ? 0x65dcee:0xe4fcff,angle))
        }
        for i in 0..<28 {
            let a=Float(i)*Float.pi/14
            let f=P(cos(a),sin(a)),r=0.36+2.1*t
            let w=0.12*(1-t/Self.duration)
            boxes.append(Box(center+f*r,-0.97,w,0.035,r*0.19,0xcaf8ff,a))
        }
    }
}

extension Game {
    var climbingOut:Bool {waterMotion?.exitDirection != nil}
    var immersion:Float {waterMotion?.immersion ?? (swimming ? 1:0)}
    func updateWaterMotion(_ dt:Float){
        if var spray=splash {
            spray.age+=dt
            splash=spray.age<Splash.duration ? spray:nil
        }
        guard var motion=waterMotion else{return}
        let before=motion.immersion
        motion.elapsed+=dt
        if motion.exitDirection==nil && before<0.46 && motion.immersion>=0.46 {
            splash=Splash(center:pos)
            playSound?(.splash)
        }
        waterMotion=motion.progress<1 ? motion:nil
    }
}

extension Sewer {
    struct Rat {
        let pos:P, forward:P
        func draw(at time:Float,into boxes:inout [Box]){
            let right=P(-forward.y,forward.x), angle=atan2(forward.x,-forward.y)
            let step=sin(time*19+pos.x)
            func part(_ x:Float,_ y:Float,_ z:Float,_ w:Float,_ h:Float,_ d:Float,_ color:Int){
                boxes.append(Box(pos+right*x+forward*z,Sewer.floor+y,w,h,d,color,angle,radius:min(w,h,d)*0.42))
            }
            part(0,0.15+abs(step)*0.025,0,0.32,0.28,0.54,0x79665d)
            part(0,0.19,0.27,0.24,0.21,0.26,0x998477)
            part(0,0.16,0.41,0.085,0.07,0.075,0xf49196)
            for side:Float in [-1,1] {
                part(side*0.1,0.30,0.21,0.11,0.13,0.07,0xe19693)
                part(side*0.088,0.23,0.36,0.05,0.05,0.05,0x151222)
                for end:Float in [-1,1] {
                    part(side*0.12,0.05,end*(0.16+side*step*0.06),0.08,0.09,0.13,0xd69287)
                }
            }
            for i in 0..<6 {
                let t=Float(i)
                part(t*0.019*sin(time*9-t*0.55),0.065,-0.24-t*0.065,0.05,0.05,0.1,0xd69287)
            }
        }
    }
    // Opposite circuits pass all four ladders via the central avenue.
    static func rats(at time:Float)->[Rat] {
        let perLoop=5
        var rats=[Rat]()
        rats.reserveCapacity(2*perLoop)
        for i in 0..<perLoop {
            let offset=Float(i)*240/Float(perLoop)
            let distance=(time*2.4+3+offset).truncatingRemainder(dividingBy:240)
            let start=P(-40.65,-8)
            var p=start,d=distance
            for (axis,span) in [(P(1,0),Float(40)),(P(0,-1),80),(P(-1,0),40),(P(0,1),80)] {
                if d<span {
                    p+=axis*d
                    rats.append(Rat(pos:p,forward:axis))
                    rats.append(Rat(pos:P(0,-96)-p,forward:-axis))
                    break
                }
                p+=axis*span;d-=span
            }
        }
        return rats
    }
}
