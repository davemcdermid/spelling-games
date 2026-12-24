import simd
extension Island {
    mutating func landmarks(){
        let red=0xe53e45,cream=0xfff2d2,navy=0x223c59,wood=0xa45b30
        // The beacon marks the north end of the main road.
        let beacon=P(0,-106)
        walls.append((beacon,2.5))
        for i in 0..<6 {
            let width:Float=5-Float(i)*0.38
            blocks.append(Box(beacon,1.2+Float(i)*2.4,width,2.42,width,i%2==0 ? cream:red,radius:0.36))
        }
        blocks.append(Box(beacon+P(0,2.5),1.22,1.45,2.44,0.16,navy))
        for y:Float in [4,8.7,13.3] {
            blocks.append(Box(beacon+P(0,2.59-y*0.08),y,0.86,1.13,0.21,navy,radius:0.1))
        }
        blocks.append(Box(beacon,14.45,5,0.48,5,navy))
        blocks.append(Box(beacon,15.87,2.85,2.58,2.85,0xffdb54,radius:0.52,material:4))
        for x:Float in [-1.45,1.45] {
            for z:Float in [-1.45,1.45] {
                blocks.append(Box(beacon+P(x,z),15.87,0.22,2.55,0.22,navy))
            }
        }
        for i in 0..<4 {
            let w=4.5-Float(i)
            blocks.append(Box(beacon,17.25+Float(i)*0.45,w,0.48,w,red))
        }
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
            // Fishing boats moored alongside the wooden pier.
            let boat=P(4.5*side,122)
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
            let hull=dir*(shore(dir)+11)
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
        let center=radial*(shore(radial)+25)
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
                // One bay on each block's northern and western street.
                parkedCar(center+P(3.7,-17.95),along:P(1,0),paint:paints[(i*2+j)%6])
                parkedCar(center+P(-17.95,3.7),along:P(0,-1),paint:paints[(i+3*j+2)%6])
                if j==0 {parkedCar(center+P(-3.7,17.95),along:P(-1,0),paint:paints[(i+3)%6])}
            }
        }
    }
    mutating func parkedCar(_ p:P,along axis:P,paint:Int){
        let side=P(-axis.y,axis.x),yaw=atan2(axis.y,axis.x)
        let dark=0x1a2940
        func part(_ x:Float,_ y:Float,_ z:Float,_ w:Float,_ h:Float,_ d:Float,_ color:Int,_ r:Float=0,_ material:Float=0){
            blocks.append(Box(p+axis*x+side*z,y,w,h,d,color,yaw,radius:r,material:material))
        }
        for x:Float in [-1.32,0,1.32] {walls.append((p+axis*x,0.68))}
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
