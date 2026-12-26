import Foundation
import simd
extension Island {
    mutating func landmarks(){
        let red=0xe53e45,cream=0xfff2d2,navy=0x223c59,wood=0xa45b30
        lighthouse()
        // City plaza, fountains and benches.
        for side:Float in [-1,1] {
            let plaza=P(side*10,0)
            blocks.append(Box(plaza,0.025,11.5,0.05,11.5,0xdabda3))
            walls.append((plaza,2.38))
            blocks.append(Box(plaza,0.32,4.8,0.64,4.8,0xffe1bb,radius:0.26))
            blocks.append(Box(plaza,0.67,4.3,0.12,4.3,0x1abce8,material:2))
            blocks.append(Box(plaza,1.36,0.64,1.5,0.64,cream))
            blocks.append(Box(plaza,2,2.42,0.32,2.42,cream,radius:0.15))
            blocks.append(Box(plaza,2.23,2.18,0.18,2.18,0x33caff,material:2))
            for dir:Float in [-1,1] {
                let seat=plaza+P(0,dir*4.2)
                blocks.append(Box(seat,0.57,3,0.15,0.9,wood))
                blocks.append(Box(seat+P(0,-dir*0.4),1.01,3,0.64,0.14,wood))
                for n:Float in [-1,0,1] {
                    walls.append((seat+P(n,0),0.48))
                    blocks.append(Box(seat+P(n,0),0.3,0.14,0.6,0.74,navy))
                }
            }
            let pole=P(3.6*side,-48+side*3.6)
            walls.append((pole,0.24))
            blocks.append(Box(pole,1.65,0.18,3.3,0.18,navy))
            blocks.append(Box(pole,3.58,0.65,1.58,0.54,navy,radius:0.09))
            for i in 0...2 {
                blocks.append(Box(pole+P(0,0.28*side),4.04-Float(i)*0.46,0.37,0.37,0.14,[0x561b25,0x60411c,0x164f42][i],radius:0.07))
            }
            for j in -5...5 {
                blocks.append(Box(P(Float(j)*0.52,-48+side*4.6),0.04,0.29,0.035,1.45,cream))
            }
            // Produce stands between the two rows of village cottages.
            for i in 0...2 {
                let stall=villages[side<0 ? 0:1]+P(Float(i-1)*16+4,-1.25)
                let color=[red,0x1eac88,0xffae25][i]
                for n:Float in [-1,0,1] {
                    walls.append((stall+P(n,0),0.66))
                    if n != 0 {blocks.append(Box(stall+P(n*1.38,0),1.27,0.14,2.54,0.14,wood))}
                }
                blocks.append(Box(stall,0.56,3.2,1.12,1.32,wood))
                // Each stall has a hanging sign with a matching fruit emblem.
                let sign=stall+P(0,1)
                for s:Float in [-1,1] {blocks.append(Box(sign+P(s*0.49,0),2.14,0.055,0.46,0.06,wood))}
                blocks.append(Box(sign,1.98,1.33,0.7,0.1,wood,radius:0.05))
                blocks.append(Box(sign+P(0,0.07),1.98,1.18,0.57,0.08,navy))
                blocks.append(Box(sign+P(0,0.15),1.93,0.4,0.37,0.18,[0xff5040,0xffc73a,0x83df44][i],radius:0.09))
                blocks.append(Box(sign+P(0.09,0.15),2.16,0.21,0.09,0.12,0x7cdf50))
                // Slatted counters and scalloped valances.
                for y:Float in [0.18,0.48,0.78,1.08] {
                    blocks.append(Box(stall+P(0,0.68),y,3.17,0.055,0.07,0xe1a561))
                }
                for j in -3...3 {
                    let x=Float(j)*0.5
                    blocks.append(Box(stall+P(x,0.66),1.18,0.46,0.1,0.07,0xd59144))
                    blocks.append(Box(stall+P(x,0.94),2.47,0.5,0.34,0.16,j%2==0 ? color:cream,radius:0.07))
                    blocks.append(Box(stall+P(x,0),2.62,0.5,0.26,2.1,j%2==0 ? color:cream,pitch:0.13))
                    for k:Float in [-0.29,0.22] {
                        blocks.append(Box(stall+P(x*0.86,k),1.28,0.41,0.37,0.41,[0xff4535,0x87dd32,0xffab16][(j+3)/3],radius:0.18))
                    }
                }
            }
            // Fishing boats beyond the pier.
            let boat=mooring(normalize(P(6*side,140)),radius:3.3)
            blocks.append(Box(boat,-0.62,2.8,1.3,5.9,side>0 ? red:0x2279d7,radius:0.61))
            blocks.append(Box(boat,0.04,2.72,0.22,5.54,cream))
            blocks.append(Box(boat,0.77,2.1,1.36,2,0x236386,material:3))
            blocks.append(Box(boat,1.52,2.5,0.2,2.46,cream))
            blocks.append(Box(boat,2.35,0.09,1.68,0.09,navy))
            blocks.append(Box(boat+P(0.48,0),2.86,0.94,0.55,0.09,red))
        }
        for i in 0..<24 {
            let z=112+Float(i)*0.55
            blocks.append(Box(P(0,z),0.05,4,0.1,0.53,i%2==0 ? 0xce8347:0xe8a663))
            if i%4==0 {
                for side:Float in [-1,1] {
                    let post=P(side*1.88,z)
                    walls.append((post,0.16))
                    blocks.append(Box(post,-0.1,0.31,2.34,0.31,wood))
                    blocks.append(Box(post,0.9,0.36,0.14,0.36,cream))
                }
            }
        }
    }
}

extension Island {
    mutating func decorateCoastAndVillages(){
        let flags=[0xff5c47,0xffcf41,0x10b9b2,0xfff1d8,0x7966ee]
        // Bunting runs from eave to eave above each market.
        for village in villages {
            for offset:Float in [-16,0,16] {
                let start=village+P(offset,0)
                for i in -6...6 {
                    let t=Float(i)/6
                    let p=start+P(0,t*3.9)
                    let y=3.65+0.64*t*t
                    blocks.append(Box(p,y,0.05,0.05,0.7,0x4c3840,pitch:-0.32*t))
                    if i%3==0 {blocks.append(Box(p+P(0.08,0),y-0.16,0.2,0.23,0.2,0xffdf92,radius:0.09,material:7))}
                    let color=flags[(i+6)%flags.count]
                    blocks.append(Box(p,y-0.19,0.06,0.37,0.47,color))
                    blocks.append(Box(p,y-0.44,0.06,0.16,0.22,color))
                }
            }
        }
        // Small sailing boats in the bays, with stepped triangular sails and pennants.
        for (index,angle) in [Float(0.65),1.31,2.24,3.82,4.76,5.52].enumerated(){
            let dir=P(sin(angle),cos(angle))
            let hull=mooring(dir,radius:3.7)
            let paint=flags[index%flags.count]
            blocks.append(Box(hull,-0.58,6.8,1.55,2.55,paint,angle,radius:0.72))
            blocks.append(Box(hull,0.18,6.4,0.25,2.36,0xffedd2,angle))
            blocks.append(Box(hull,3.31,0.14,6.3,0.14,0x653729,angle))
            let axis=P(cos(angle),sin(angle))
            for i in 0..<9 {
                let w=Float(9-i)*0.31
                let y=Float(i)*0.55+1.14
                blocks.append(Box(hull+axis*(w/2+0.13),y,w,0.56,0.12,i==2 || i==6 ? paint:0xfff6e5,angle))
                blocks.append(Box(hull-axis*(w*0.36+0.18),y,w*0.72,0.56,0.12,0xffedc5,angle))
            }
            blocks.append(Box(hull+axis*0.64,6.2,1.24,0.56,0.08,paint,angle))
        }
        // Suspended gulls around the pier and lighthouse.
        for i in 0..<16 {
            let p=P(Float(i%8-4)*4,i<8 ? 114:-102)
            for side:Float in [-1,1] {
                let y=Float(i%3)*1.4+7
                blocks.append(Box(p+P(side*0.42,Float(i%4)),y,0.3,0.12,0.94,0xfff8eb,1.57,pitch:side*0.36))
            }
        }
    }
}

extension Game {
    // Both signals serve opposing directions along the same road.
    static func signalLights(at seconds:Float)->[Int] {
        switch seconds.truncatingRemainder(dividingBy:14) {
        case 0..<5:return [0]
        case 5..<6:return [0,1]
        case 6..<12:return [2]
        default:return [1]
        }
    }
    func animatePlaza(into boxes:inout [Box]){
        let active=Self.signalLights(at:time)
        for side:Float in [-1,1] {
            let pole=P(3.6*side,-48+side*3.6)
            if length_squared(pole-pos)<90*90 {
                for i in active {
                    let c=[0xff343b,0xffc329,0x37ff94][i]
                    boxes.append(Box(pole+P(0,0.36*side),4.04-Float(i)*0.46,0.35,0.35,0.04,c,material:4))
                }
            }
            let p=P(side*10,0)
            guard length_squared(p-pos)<55*55 else{continue}
            let pulse=sin(time*2.7+side)
            let height=1.36+0.26*pulse
            boxes.append(Box(p,2.26+height/2,0.27,height,0.27,0x4acbfa,material:4))
            // Follow a ballistic arc from each lip to the pool. Phase offsets
            // keep the streams continuous while individual droplets travel.
            for j in 0..<8 {
                let angle=Float(j)*Float.pi/4
                let dir=P(sin(angle),cos(angle))
                let upper=j%2==0
                let start:Float=upper ? 0:1.03
                let distance:Float=upper ? 0.89:0.84
                let source:Float=upper ? 2.26+height:2.27
                let pool:Float=upper ? 2.28:0.73
                let clock=time*(upper ? 1.38:1.12)+Float(j)*0.17
                let phase=clock-floor(clock)
                let count=upper ? 7:10
                for k in 0..<count {
                    let t=(Float(k)+phase)/Float(count)
                    let y=source+(pool-source)*t+1.1*t*(1-t)
                    let size:Float=k%3==0 ? 0.114:0.091
                    let color=k%3==0 ? 0xc3faff:0x58d6ff
                    boxes.append(Box(p+dir*(start+distance*t),y,size,size*1.5,size,color,material:4))
                }
                let impact=p+dir*(start+distance)
                let splash=4*phase*(1-phase)
                boxes.append(Box(impact+dir*(0.21*phase),pool+0.18*splash,0.11,0.09,0.11,0xe2ffff,material:4))
                boxes.append(Box(impact,pool+0.02,0.23+phase*0.18,0.04,0.22,0xaff7ff,material:4))
            }
        }
    }
}

extension Island {
    mutating func offshoreShip(_ angle:Float,cargo:Bool){
        let radial=P(sin(angle),cos(angle))
        let center=mooring(radial,radius:11.5)
        let heading:Float=cargo ? -angle:Float.pi-angle
        let axis=P(cos(heading),sin(heading))
        let beam=P(-axis.y,axis.x)
        let navy=0x183557,cream=0xfff4da,glass=0x176285
        let paint=cargo ? 0xd84931:0x198aba
        func part(_ x:Float,_ y:Float,_ z:Float,_ w:Float,_ h:Float,_ d:Float,_ color:Int,_ radius:Float=0){
            blocks.append(Box(center+axis*x+beam*z,y,w,h,d,color,heading,radius:radius))
        }
        // Waterline, hull and narrowing bow.
        part(0,-0.63,0,18,1.4,5.2,paint,0.62)
        part(0,0.55,0,18.6,1.65,5.6,navy,0.72)
        part(0,1.4,0,18.5,0.32,5.6,cream,0.14)
        for i in 0..<4 {
            let x=9.35+Float(i)*0.52
            let width=4.6-Float(i)*1.08
            part(x,0.23,0,0.92,2.4,width,navy,0.26)
            part(x,1.43,0,0.92,0.31,width,cream,0.12)
        }
        if cargo {
            let colors=[0xf59b28,0x1caca6,0xe85538,0x4076cd]
            for row in 0..<2 {
                for col in 0..<3 {
                    for level in 0..<(col==1 ? 1:2) {
                        part(Float(col)*4.1-1.9,2.48+Float(level)*1.9,Float(row)*2.46-1.23,
                             3.95,1.84,2.35,colors[(col+row+level*2)%4],0.08)
                    }
                }
            }
        } else {
            for level in 0..<2 {
                let y=2.45+Float(level)*1.83
                part(0,y,0,15,1.82,4.6,cream,0.36)
                for side:Float in [-1,1] {
                    for i in -5...5 {part(Float(i)*1.25,y,side*2.3,0.87,0.86,0.09,glass,0.04)}
                }
                part(0,y+0.92,0,15.5,0.2,5,paint,0.09)
            }
        }
        let bridge:Float=cargo ? -6.3:5
        if cargo {part(bridge,3.4,0,4,3.8,4.5,cream,0.22)}
        part(bridge,5.92,0,4.4,1.4,4.9,cream,0.25)
        part(bridge,6.05,0,4.48,0.69,4.98,glass,0.19)
        part(bridge,6.75,0,4.8,0.3,5.2,cream,0.13)
        part(bridge,7.96,0,0.15,2.2,0.15,navy)
        part(bridge-0.84,8.59,0,1.65,0.87,0.12,0xff5331)
        if !cargo {
            for x:Float in [-4,-1] {
                part(x,6.42,0,1.9,2.6,2.3,0xffb622,0.36)
                part(x,7.56,0,2,0.68,2.4,navy,0.25)
            }
        }
    }
}

extension Island {
    mutating func litterBin(_ p:P,_ face:P,blue:Bool){
        let paint=blue ? 0x197caa:0x168363,metal=0x1b3445
        let yaw=atan2(-face.x,face.y)
        walls.append((p,0.38))
        blocks.append(Box(p,0.54,0.74,1.02,0.74,paint,radius:0.1))
        blocks.append(Box(p,0.13,0.79,0.18,0.79,metal,radius:0.06))
        blocks.append(Box(p,1.07,0.85,0.18,0.85,metal,radius:0.08))
        blocks.append(Box(p,1.19,0.66,0.1,0.65,paint,radius:0.05))
        for side:Float in [-1,1] {
            let front=p+face*(side*0.38)
            blocks.append(Box(front,0.82,0.5,0.2,0.045,0x0d1d29,yaw,radius:0.02))
            blocks.append(Box(front,0.48,0.28,0.19,0.04,0xfff6db,yaw))
        }
    }

    // Painted road symbol and arrow point towards the central avenue (x=0).
    mutating func avenueSign(_ p:P){
        let direction:Float=p.x<0 ? 1:-1
        let white=0xfff2ce,navy=0x233b56
        walls.append((p,0.17))
        blocks.append(Box(p,1.48,0.14,2.96,0.14,navy))
        blocks.append(Box(p,0.23,0.36,0.43,0.36,navy,radius:0.05))
        blocks.append(Box(p,2.8,2.46,1.13,0.15,white,radius:0.07))
        for face:Float in [-1,1] {
            func mark(_ x:Float,_ y:Float,_ w:Float,_ h:Float,_ depth:Float,_ color:Int){
                blocks.append(Box(p+P(direction*x,face*depth),2.8+y,w,h,0.04,color))
            }
            mark(0,0,2.31,0.99,0.09,0x126b76)
            mark(-0.71,0,0.6,0.83,0.12,navy)
            for edge:Float in [-1,1] {
                mark(-0.71+edge*0.23,0,0.045,0.8,0.15,white)
                mark(-0.71,edge*0.2,0.065,0.23,0.15,0xffc641)
            }
            mark(0.29,0,1.03,0.16,0.13,white)
            for j in 0...3 {
                mark(0.54+Float(j)*0.11,0,0.12,0.69-Float(j)*0.17,0.16,white)
            }
        }
    }

    // Street furniture occupies the outer edge of the pavement. Keep the
    // middle of each frontage and the corners clear for doors and turns.
    mutating func cityStreets(){
        let paints=[0xff5347,0x2e86df,0xffb724,0x20afa1,0xf4ead5,0x9666d5]
        for (i,x) in [Float(-60),-20,20,60].enumerated(){
            for (j,z) in [Float(-28),-68].enumerated(){
                let center=P(x,z)
                for n in [P(0,1),P(0,-1),P(1,0),P(-1,0)] {
                    let along=P(n.y,-n.x)
                    let edge=center+n*16.35
                    let tree=edge+along*13.25
                    let shade=(i+j)%2==0 ? 0x299b65:0x52b83d
                    walls.append((tree,0.37))
                    blocks.append(Box(tree,0.14,0.98,0.23,0.98,0x64758a,radius:0.08))
                    blocks.append(Box(tree,0.27,0.83,0.09,0.83,0x573626))
                    blocks.append(Box(tree,1.56,0.31,2.68,0.31,0x89552e))
                    blocks.append(Box(tree,3.18,2.19,1.86,2.19,shade,radius:0.74,landscape:.canopy))
                    blocks.append(Box(tree+along*0.16,4.15,1.65,1.12,1.65,0x80d64e,radius:0.51,landscape:.canopy))
                    let seat=edge-along*3.8
                    if (n.x==0)==((i+j)%2==0) {
                        litterBin(edge-along*1.8,n,blue:n.x+n.y>0)
                    }
                    if n.y != 0 && (n.y>0)==(j==1) {
                        avenueSign(edge-along*12.6)
                    }
                    let angle=atan2(along.y,along.x)
                    for k:Float in [-1,0,1] {
                        walls.append((seat+along*(k*0.83),0.39))
                        blocks.append(Box(seat+n*(0.26*k),0.55,2.58,0.12,0.22,0xcd7838,angle))
                        if k != 0 {
                            let leg=seat+along*(k*0.94)
                            blocks.append(Box(leg,0.28,0.14,0.54,0.65,0x253953,angle))
                            blocks.append(Box(leg-n*0.33,0.77,0.12,0.86,0.13,0x253953,angle))
                        }
                    }
                    for h:Float in [0.82,1.1] {
                        blocks.append(Box(seat-n*0.33,h,2.58,0.22,0.12,0xe59949,angle))
                    }
                }
                if i==1 {
                    let a=SIMD3<Float>(x-13.09,4.71,z-16.35)
                    birdRoutes.append(BirdRoute(start:a,end:a+SIMD3<Float>(40,0,0)))
                }
                traffic.append(CityCar(center:center,paint:paints[(i*2+j)%6],distance:Float(i*31+j*53)))
            }
        }
    }
}

struct CityCar {
    let center:P,paint:Int
    var distance:Float
    var keepLeft=CityCar.drivesOnLeft(Locale.current.regionCode ?? "")
    static func drivesOnLeft(_ region:String)->Bool {
        leftTraffic.contains(region.uppercased())
    }
    private static let leftTraffic:Set<String> = [
        "AG","AI","AU","BB","BD","BM","BN","BS","BT","BW","CC","CK","CX","CY",
        "DM","FJ","FK","GB","GD","GG","GS","GY","HK","ID","IE","IM","IN","IO",
        "JE","JM","JP","KE","KI","KN","KY","LC","LK","LS","MO","MS","MT","MU",
        "MV","MW","MY","MZ","NA","NF","NP","NR","NU","NZ","PG","PK","PN","SB",
        "SC","SG","SH","SR","SZ","TC","TH","TK","TL","TO","TT","TV","TZ","UG",
        "VC","VG","VI","WS","ZA","ZM","ZW"
    ]
    static let quarter:Float=30+3.5*Float.pi/2
    // Each block has its own lane. Join the straight sections with tangent arcs.
    func pose(_ travel:Float)->(P,P){
        // The lane hugs the block. Reverse both travel and heading for left traffic.
        let lap=4*Self.quarter
        let progress=travel.truncatingRemainder(dividingBy:lap)
        let (point,tangent)=clockwise(keepLeft ? lap-progress:progress)
        return (point,keepLeft ? -tangent:tangent)
    }
    private func clockwise(_ travel:Float)->(P,P){
        let side=Int(travel/Self.quarter)%4
        let along=[P(1,0),P(0,1),P(-1,0),P(0,-1)][side]
        let inward=P(-along.y,along.x)
        let t=travel.truncatingRemainder(dividingBy:Self.quarter)
        if t<30 {return (center+along*(t-15)-inward*18.5,along)}
        let angle=(t-30)/3.5
        let heading=along*cos(angle)+inward*sin(angle)
        let corner=center+(along-inward)*15
        return (corner+P(heading.y,-heading.x)*3.5,heading)
    }
    static let roofHeight:Float=1.74
    // Test the player's circular footprint against the rotated body, including
    // bumpers and wheels. The same shape moves with the car around corners.
    static func overlaps(_ player:P,at center:P,along axis:P)->Bool {
        let offset=player-center
        let x=max(0,abs(dot(offset,axis))-2.1)
        let z=max(0,abs(dot(offset,P(-axis.y,axis.x)))-0.92)
        return x*x+z*z<0.45*0.45
    }
    func overlaps(_ player:P)->Bool {
        let (center,axis)=pose(distance)
        return Self.overlaps(player,at:center,along:axis)
    }
    mutating func advance(_ dt:Float,player:P,feet:Float,npcs:[P]=[],red:Bool=false){
        let travel=dt*Tuning.carSpeed,start=distance
        let steps=max(1,Int(ceil(travel/0.2)))
        for i in 1...steps {
            let next=(start+travel*Float(i)/Float(steps)).truncatingRemainder(dividingBy:4*Self.quarter)
            let (p,axis)=pose(next)
            // Stop before the plaza poles on both north-south approaches.
            // Cars already beyond the line should finish their turn.
            if red && abs(p.x)<3 && abs(axis.y)>0.99 {
                let line:Float = -48-axis.y*(3.6+2.1+0.4)
                if (pose(distance).0.y-line)*axis.y<=0 && (p.y-line)*axis.y>0 {return}
            }
            func blocked(_ point:P)->Bool {
                let relative=point-p
                return Self.overlaps(point,at:p,along:axis) ||
                    (abs(dot(relative,P(-axis.y,axis.x)))<1.55 && (0...3.3).contains(dot(relative,axis)))
            }
            if feet<=Self.roofHeight && blocked(player) {return}
            if npcs.contains(where:blocked) {return}
            distance=next
        }
    }
    func draw(into blocks:inout [Box]){
        let (p,axis)=pose(distance)
        let side=P(-axis.y,axis.x),yaw=atan2(axis.y,axis.x)
        let dark=0x1a2940
        func part(_ x:Float,_ y:Float,_ z:Float,_ w:Float,_ h:Float,_ d:Float,_ color:Int,_ r:Float=0,_ material:Float=0){
            blocks.append(Box(p+axis*x+side*z,y,w,h,d,color,yaw,radius:r,material:material))
        }
        part(0,0.45,0,3.94,0.36,1.48,dark,0.13)
        part(0,0.76,0,4.08,0.62,1.54,paint,0.2)
        part(-0.14,1.27,0,2.54,0.73,1.38,0x174574,0.21,3)
        part(-0.15,1.66,0,2.33,0.16,1.41,paint,0.07)
        for s:Float in [-1,1] {
            part(-0.19,1.31,s*0.69,0.13,0.6,0.06,dark)
            part(0.93,1.2,s*0.8,0.27,0.15,0.22,paint,0.06)
            part(2.02,0.8,s*0.47,0.09,0.2,0.36,0xffefba,0.04,7)
            part(-2.02,0.8,s*0.47,0.1,0.23,0.38,0xef3034,0.04,4)
            part(2.03*s,0.56,0,0.12,0.15,1.37,0xc4d0dd)
            for x:Float in [-1.29,1.29] {
                part(x,0.39,s*0.73,0.78,0.78,0.27,0x152034,0.13)
                part(x,0.39,s*0.88,0.42,0.42,0.07,0xcbd7e0,0.03)
            }
        }
    }
}

struct BirdRoute {
    let start:SIMD3<Float>
    var end:SIMD3<Float>
    func draw(_ time:Float,_ index:Int,into boxes:inout [Box]){
        let flight=length(end-start)/Tuning.birdSpeed
        let phase=time.truncatingRemainder(dividingBy:2*(flight+Tuning.birdRest))
        let returning=phase>=flight+Tuning.birdRest
        let t=min(1,(returning ? phase-flight-2:phase)/flight)
        let from=returning ? end:start,to=returning ? start:end
        let axis=normalize(P(to.x-from.x,to.z-from.z)),side=P(-axis.y,axis.x)
        let yaw=atan2(axis.y,axis.x)
        let arc=sin(t*Float.pi)
        let point=from+(to-from)*t
        let pos=P(point.x,point.z)
        let y=point.y+0.19+arc*3.4
        let color=[0x236ccc,0xdd5239,0x269d85,0x7154b8][index%4]
        boxes.append(Box(pos,y,0.57,0.34,0.32,color,yaw,radius:0.15))
        boxes.append(Box(pos+axis*0.21,y+0.15,0.31,0.3,0.28,color,yaw,radius:0.13))
        boxes.append(Box(pos+axis*0.42,y+0.13,0.18,0.085,0.12,0xffaf1e,yaw))
        boxes.append(Box(pos-axis*0.34,y+0.05,0.3,0.07,0.22,0x213353,yaw))
        let flap:Float=t==1 ? 1.32:arc>0.85 ? -0.18:sin(time*22)*0.82
        for sign:Float in [-1,1] {
            boxes.append(Box(pos+axis*0.26+side*(sign*0.133),y+0.19,0.06,0.06,0.04,0x121b2a,yaw))
            let span:Float=t==1 ? 0.23:0.64
            let wing=pos+side*(sign*(0.12+cos(flap)*span/2))
            boxes.append(Box(wing,y+0.06-sin(flap)*span/2,0.31,0.075,span,0x243b60,yaw,radius:0.03,pitch:sign*flap))
        }
    }
}

extension Game {
    func drawWildlife(into boxes:inout [Box]){
        let (location,heading)=dog.pose(time)
        drawAnimal(location,heading,false,time*10,dog.moving ? 1:0,base:dog.height,into:&boxes)
        if let (a,b)=world.bearTrail {
            let phase=time*Tuning.bearPace
            let bear=a+(b-a)*(0.5-0.5*cos(phase))
            let turn=atan2(b.y-a.y,b.x-a.x)+Float.pi*0.5*(1-tanh(6*sin(phase)))
            drawAnimal(bear,P(cos(turn),sin(turn)),true,-cos(phase)*18,abs(sin(phase)),into:&boxes)
        }
        for (i,route) in world.birdRoutes.enumerated(){
            route.draw(time+Float(i)*2.7,i,into:&boxes)
        }
    }

    private func drawAnimal(_ p:P,_ f:P,_ bear:Bool,_ phase:Float,_ stride:Float,base:Float=0,into boxes:inout [Box]){
        let side=P(-f.y,f.x),angle=atan2(f.y,f.x)
        let scale:Float=bear ? 1.65:1
        let fur=bear ? 0x673d29:0xd88732, dark=bear ? 0x40271e:0x76381d
        let cream=bear ? 0xbc8755:0xffedcd
        let bob=abs(sin(phase))*0.045*stride
        func part(_ x:Float,_ y:Float,_ z:Float,_ w:Float,_ h:Float,_ d:Float,_ color:Int,_ radius:Float){
            let center=p+(f*x+side*z)*scale
            boxes.append(Box(center,base+y*scale,w*scale,h*scale,d*scale,color,angle,radius:radius*scale))
        }
        part(0,0.61+bob,0,1.16,bear ? 0.81:0.49,bear ? 0.75:0.46,fur,0.22)
        if bear {part(0.29,0.83+bob,0,0.77,0.56,0.74,fur,0.26)}
        else {
            part(0.46,0.75+bob,0,0.25,0.48,0.49,cream,0.11)
            part(0.5,0.86+bob,0,0.34,0.11,0.52,0x18bac6,0.05)
        }
        part(0.57,1+bob,0,0.57,0.53,0.55,fur,0.18)
        part(0.85,0.93+bob,0,0.31,0.25,0.34,cream,0.1)
        part(1,0.98+bob,0,0.11,0.12,0.17,0x241e22,0.045)
        for s:Float in [-1,1] {
            part(0.83,1.09+bob,s*0.15,0.07,0.085,0.075,0x141821,0.032)
            part(0.46,(bear ? 1.26:1.07)+bob,s*0.255,0.23,bear ? 0.22:0.39,0.16,dark,0.08)
            for end:Float in [-1,1] {
                let cycle=sin(phase)*s*end*stride
                let lift=max(0,cos(phase)*s*end)*stride*0.12
                let x=end*0.38+cycle*0.16,z=s*(bear ? 0.23:0.145)
                let width:Float=bear ? 0.245:0.145
                part(x,0.33+lift,z,width,0.49,width,fur,0.065)
                part(x+0.04,0.09+lift,z,width+0.08,0.16,width,bear ? dark:cream,0.06)
            }
        }
        if bear {part(-0.59,0.71+bob,0,0.2,0.19,0.19,dark,0.09)}
        else {
            for i in 0...3 {
                let t=Float(i)/3
                part(-0.54-t*0.32,0.7+t*0.34+bob,t*sin(phase*1.4)*0.23,0.19,0.19,0.16,i==3 ? cream:fur,0.075)
            }
        }
    }
}

struct Companion {
    enum State {case roaming,following,waiting}
    var state=State.roaming
    var pausedTime:Float=0
    static func footprint(_ p:P,_ axis:P)->[P] {[p-axis*0.5,p,p+axis*0.65]}
    var following:Bool {state == .following}
    var moving=true
    mutating func waitOutside(){
        state = .waiting
        moving=false
        trail.removeAll(keepingCapacity:true)
    }
    var position=P.zero,heading=P(0,1)
    var height:Float=0,nextBark:Float=0
    var trail=[SIMD3<Float>]()
    func pose(_ time:Float)->(P,P){
        if state != .roaming {return (position,heading)}
        let route=CityCar(center:P(-20,-28),paint:0,distance:0,keepLeft:false)
        let scale:Float=20/18.5
        let (point,axis)=route.pose((time-pausedTime)*Tuning.Dog.roamSpeed/scale+CityCar.quarter+23)
        return (route.center+(point-route.center)*scale,axis)
    }
}

extension Game {
    func updateDog(_ dt:Float){
        if dog.state == .roaming {
            let (p,f)=dog.pose(time)
            dog.moving = !world.carBlocksDog(p,f)
            if !dog.moving {dog.pausedTime+=dt}
        }
        let (location,axis)=dog.pose(time)
        let gap=length(pos-location)
        guard !swimming && world.house(pos)==nil && ride==nil && !parachute && ground<0.1 && gap<=Tuning.Dog.separation else {
            if dog.following {dog.waitOutside()}
            return
        }
        if !dog.following {
            guard feet<2 && gap<=Tuning.Dog.approach && world.clear(location,pos) else{return}
            dog.state = .following
            dog.position=location;dog.heading=axis
        }
        // Only record outdoor footsteps. Discard the trail when separated.
        let player=SIMD3<Float>(pos.x,ground,pos.y)
        var here=SIMD3<Float>(location.x,dog.height,location.y)
        if dog.trail.isEmpty || length(player-dog.trail.last!)>0.15 {dog.trail.append(player)}
        var travel=min(dt*Tuning.Dog.catchUpSpeed,max(0,length(player-here)-Tuning.Dog.followingGap))
        dog.moving=travel>0
        if !dog.moving && world.clear(location,pos,ground) {dog.trail.removeAll(keepingCapacity:true)}
        if dog.trail.count>256 {dog.trail.removeFirst(dog.trail.count-256)}
        let originalTrail=dog.trail
        while travel>0,let target=dog.trail.first {
            let delta=target-here,dist=length(delta)
            let flat=P(delta.x,delta.z)
            if length(flat)>0.001 {dog.heading=normalize(flat)}
            if dist<=travel {
                here=target;travel-=dist;dog.trail.removeFirst()
            } else {
                here+=delta*(travel/dist);travel=0
            }
        }
        // Keep the dog outside even if a shortcut would cross an open doorway.
        let next=P(here.x,here.z)
        if next != location {
            let steps=max(1,Int(ceil(length(next-location)/0.2)))
            for i in 1...steps {
                let point=location+(next-location)*(Float(i)/Float(steps))
                if min(dog.height,here.y)<CityCar.roofHeight && world.carBlocksDog(point,dog.heading) {
                    dog.trail=originalTrail
                    dog.heading=axis
                    dog.moving=false
                    return
                }
                if world.house(point,margin:0.6) != nil {
                    dog.waitOutside()
                    return
                }
            }
        }
        dog.position=next;dog.height=here.y
        if time>=dog.nextBark && effects && foes.contains(where:{z in
            let distance=length(z.pos-dog.position)
            return distance*distance+pow(z.height-dog.height,2)<pow(Tuning.Dog.warningRadius,2)
        }) {
            playSound?(.bark)
            dog.nextBark=time+Tuning.Dog.barkInterval
        }
    }
}

extension Island {
    func carBlocksDog(_ p:P,_ axis:P)->Bool {
        Companion.footprint(p,axis).contains { point in traffic.contains{$0.overlaps(point)} }
    }
}

enum Lighthouse {
    static let center=P(0,-106)
    static let top:Float=14.4
    static let turn:Float=top/3
    static let lamp=V(center.x,top+3.4,center.y,110)
    static func beam(_ time:Float,night:Float)->V {
        let angle=time.truncatingRemainder(dividingBy:8)*Float.pi/4
        return V(normalize(SIMD3<Float>(sin(angle),-0.16,cos(angle))),0.055+night*0.945)
    }
    static func windowFits(_ normal:P,_ y:Float)->Bool {
        // The nearest turn must clear the sill, lintel and the rise across
        // the full width of the opening, including the thickness of a tread.
        let crossing=turn*atan2(normal.x,normal.y)/(2*Float.pi)
        return abs((y-crossing).remainder(dividingBy:turn))>1.04
    }
    static let steps=32
    static let railHeight:Float=1.15
    static let deckLimit:Float=3.95
    static func extent(_ p:P)->Float {max(abs(p.x),abs(p.y))}
    static func near(_ p:P)->Bool {extent(p-center)<4.6}

    // The same point lies on three turns. Select the surface nearest the
    // previous foot height, including the seam at the south-facing landing.
    static func surface(_ point:P,from height:Float,lift:Float=0)->Float? {
        let p=point-center,r=length(p),edge=extent(p)
        if height==top {
            guard edge>1.32 && (edge<=deckLimit || lift>railHeight) else{return nil}
            if p.x>=0 || edge>=3.15 {return top}
        }
        if height==0 && edge>=2.8 {
            if edge>=3.85 || (p.y>0 && abs(p.x)<0.85) {return 0}
            return nil
        }
        guard r>=1.38 && r<=2.8 else{return nil}
        let fraction=atan2(p.x,p.y)/(2*Float.pi)
        let level=fraction+round(height/turn-fraction)
        let y=max(0,min(top,level*turn))
        guard abs(y-height)<0.3 else{return nil}
        return y
    }
}

extension Island {
    mutating func lighthouse(){
        let c=Lighthouse.center,top=Lighthouse.top
        let red=0xe53e45,cream=0xfff2d2,navy=0x223c59,gold=0xffc153
        func part(_ p:P,_ y:Float,_ w:Float,_ h:Float,_ d:Float,_ paint:Int,_ angle:Float=0,_ glow:Float=0){
            blocks.append(Box(c+p,y,w,h,d,paint,angle,material:glow))
        }
        // End the masonry inside the deck, never flush with its walking surface.
        func wall(_ p:P,_ y:Float,_ w:Float,_ h:Float,_ d:Float,_ paint:Int,_ angle:Float=0){
            let trim=max(0,y+h/2-(top-0.08))
            part(p,y-trim/2,w,h-trim,d,paint,angle)
        }
        // Striped shell with narrow windows on the three outer faces.
        for i in 0..<6 {
            let y=1.2+Float(i)*2.4,paint=i%2==0 ? cream:red
            for n in [P(1,0),P(-1,0),P(0,-1),P(0,1)] {
                let face=n*3.25,side=P(n.y,-n.x),angle=atan2(side.y,side.x)
                if n.y==1 {
                    if i==0 {
                        for s:Float in [-1,1] {wall(face+side*s*2.35,y,2.1,2.4,0.3,paint)}
                    } else {wall(face,y,6.8,2.4,0.3,paint)}
                    continue
                }
                guard Lighthouse.windowFits(n,y) else {
                    wall(face,y,6.8,2.4,0.3,paint,angle)
                    continue
                }
                for s:Float in [-1,1] {
                    wall(face+side*s*1.95,y,2.9,2.4,0.3,paint,angle)
                    wall(face,y+s*0.92,1,0.56,0.3,paint,angle)
                }
                wall(face,y-0.64,1.16,0.1,0.44,navy,angle)
            }
        }
        for s:Float in [-1,1] {part(P(s*1.34,3.43),1.23,0.12,2.46,0.18,navy)}
        part(P(0,3.43),2.49,2.8,0.18,0.18,navy)
        part(P(0,3.5),2.82,0.58,0.24,0.2,gold,0,4)
        part(.zero,top/2,1.65,top,1.65,navy)
        let count=Lighthouse.steps*3,rise=top/Float(count)
        for i in 0..<count {
            let angle=(Float(i)+0.5)*2*Float.pi/Float(Lighthouse.steps)
            let radial=P(sin(angle),cos(angle)),y=min(Float(i+1)*rise,top-0.035)
            part(radial*1.9,y-0.09,2.3,0.18,0.61,i%2==0 ? 0xb96c37:0xd68945,Float.pi/2-angle)
            part(radial*2.12,y+0.01,1.73,0.022,0.055,gold,Float.pi/2-angle)
            if i%4==0 {part(radial*1.17,y+0.45,0.1,0.9,0.1,navy)}
            part(radial*1.17,y+0.9,0.29,0.1,0.12,gold,-angle)
        }
        // Leave the last half-turn open, with headroom beneath the right deck.
        part(P(2.25,0),top-0.13,4.5,0.26,9,navy)
        part(P(-3.825,0),top-0.13,1.35,0.26,9,navy)
        for s:Float in [-1,1] {
            part(P(-1.575,s*3.825),top-0.13,3.15,0.26,1.35,navy)
            for n in [P(s,0),P(0,s)] {
                let side=P(n.y,-n.x),angle=atan2(side.y,side.x)
                for i in -4...4 where n.x==0 || abs(i)<4 {part(n*4.4+side*Float(i)*1.1,top+0.55,0.1,1.1,0.1,cream)}
                for y:Float in [0.48,1.1] {part(n*4.4,top+y,8.9,0.1,0.11,red,angle)}
            }
        }
        part(.zero,top+0.44,1.85,0.88,1.85,navy)
        // Leave full jumping clearance under the lantern roof.
        part(.zero,top+1.69,1.8,1.62,1.8,navy)
        part(.zero,Lighthouse.lamp.y,1.72,1.8,1.72,0xffdb54,0,8)
        for x:Float in [-0.9,0.9] {
            for z:Float in [-0.9,0.9] {part(P(x,z),top+3.4,0.12,1.8,0.12,navy)}
        }
        for i in 0..<4 {
            let w=3.3-Float(i)*0.78
            part(.zero,top+4.42+Float(i)*0.32,w,0.34,w,red)
        }
    }
}

extension Lighthouse {
    static func scaleWall(_ zombie:inout Zombie,_ travel:Float) {
        guard let normal=zombie.lighthouseWall else{return}
        let edge=dot(zombie.pos-center,normal)
        let clearance=top+railHeight+0.1
        // Reach out under the overhang before hauling over the guard rail.
        if edge<=3.65 && zombie.height>=top {
            zombie.height=max(top,zombie.height-travel)
            if zombie.height==top {zombie.lighthouseWall=nil}
        } else if zombie.height>=clearance {
            zombie.pos-=normal*min(travel,edge-3.55)
        } else if zombie.height>=top-2.9 && edge<4.98 {
            zombie.pos+=normal*min(travel,5-edge)
        } else {
            zombie.height=min(clearance,zombie.height+travel)
        }
    }

    static func clear(_ a:P,_ b:P,_ height:Float)->Bool {
        let count=max(1,Int(ceil(length(b-a)/0.15)))
        for i in 0...count {
            let p=a+(b-a)*(Float(i)/Float(count))-center
            let edge=extent(p)
            if edge<0.95 {return false}
            if height<top && edge>=3.1 && edge<=3.4 && !(height<1 && p.y>0 && abs(p.x)<1.3) {return false}
        }
        return true
    }

    static func deckRoute(_ from:P,_ to:P)->P {
        func open(_ a:P,_ b:P)->Bool {
            let steps=max(1,Int(ceil(length(b-a)/0.15)))
            for i in 1...steps {
                let p=a+(b-a)*(Float(i)/Float(steps))
                if extent(p)<=1.32 || (p.x<0 && extent(p)<3.15) {return false}
            }
            return true
        }
        if open(from,to) {return to}
        let nodes=[from,to,P(-3.55,-3.55),P(-3.55,3.55),P(1.8,-3.55),P(1.8,3.55),P(1.8,-1.8),P(1.8,1.8)]
        return visibleWaypoint(nodes,clear:open)
    }

    static func chase(_ zombie:Zombie,to goal:P,height:Float)->P? {
        let p=zombie.pos-center,q=goal-center
        let inside=extent(p)<3.85 || (near(zombie.pos) && zombie.height>0)
        let targetInside=extent(q)<3.85 || (near(goal) && height>0)
        guard inside || targetInside else{return nil}
        let entry=P(0,2)
        if !inside {
            // Round the two back corners, then line up with the road-facing door.
            let side:Float=p.x<0 ? -4.3:4.3
            if p.y < -3.85 && abs(p.x)<4 {return center+P(side,-4.3)}
            if p.y<3.95 && abs(p.x)>0.8 {return center+P(side,4.3)}
            if abs(p.x)>0.6 {return center+P(0,4.3)}
            return center+entry
        }
        let destination:Float=targetInside ? height:0
        if zombie.height==top {
            if destination==top {return center+deckRoute(p,q)}
            if length(p-entry)>0.14 {return center+deckRoute(p,entry)}
        }
        if zombie.height==0 {
            if !targetInside {
                return center+(abs(p.x)>0.6 || p.y<1.8 ? entry:P(0,4.4))
            }
            if destination==0 {return goal}
            if length(p-entry)>0.3 {return center+entry}
        }
        // Unwrap the spiral using height so coincident turns never shortcut.
        if targetInside && destination<top && destination>0 && abs(destination-zombie.height)<0.24 {return goal}
        let sign:Float=destination>zombie.height ? 1:-1
        let angle=max(0,zombie.height*2*Float.pi/turn+sign*0.32)
        return center+P(sin(angle),cos(angle))*2
    }
}
