import simd

struct Building {
    let center:P, floors:Int, front:P
    enum Use {case home,office,shop,warehouse,church}
    let furnitureStart:Int,use:Use
    var office:Bool {use == .office}
    var layout:[(Furnishing.Kind,P)] {
        switch use {
        case .office:return Furnishing.officeLayout
        case .home:return Furnishing.homeLayout
        case .shop:return Furnishing.shopLayout
        case .church:return Furnishing.churchLayout
        case .warehouse:return Furnishing.warehouseLayout
        }
    }
    func items(at height:Float)->Range<Int> {
        let floor=Int(round(height/Self.rise))
        guard floor>=0 && floor<floors && abs(height-Float(floor)*Self.rise)<0.1 else{return 0..<0}
        let first=furnitureStart+floor*layout.count
        return first..<(first+layout.count)
    }
    // Cardinal axes keep the stair and doorway collision planes exact.
    var across:P {P(front.y,-front.x)}
    func vector(_ d:P)->P {across*d.x+front*d.y}
    func point(_ d:P)->P {center+vector(d)}
    func local(_ p:P)->P {let d=p-center;return P(dot(d,across),dot(d,front))}
    static let rise:Float=4.5
    static let lightOffset=P(-1,0),lightInset:Float=0.24
    var halfDepth:Float {use == .warehouse ? 16:6}
    var doorEnds:[Float] {use == .warehouse ? [-1,1]:[1]}
    var lightBays:[Float] {use == .warehouse ? [-10,0,10]:[0]}
    var roof:Float {Float(floors)*Self.rise}
    func contains(_ p:P,margin:Float=0)->Bool {
        let d=local(p)
        return abs(d.x)<6+margin && abs(d.y)<halfDepth+margin
    }
    var roofAccessible:Bool {floors>1}
    func stair(_ local:P)->Bool {roofAccessible && local.x>=2.4 && local.x<=5.8 && abs(local.y)<3}
    func solid(_ p:P,_ pad:Float,_ height:Float)->Bool {
        let d=local(p)
        if height>=roof+0.72 {return false}
        if abs(d.x)<5.7-pad && abs(d.y)<halfDepth-0.3-pad {return false}
        let door=height<1.1 && (use == .warehouse ? abs(d.y):d.y)>halfDepth-2 && abs(d.x)<1.65-pad
        return !door
    }
    // Run a continuous slope through the centres of the visible treads.
    // Movement, camera height and shot calculations all use this surface.
    func surface(_ p:P,below height:Float)->Float {
        guard roofAccessible else{return 0}
        let d=local(p)
        if stair(d) {
            let step=(3-d.y)*(Self.rise/6)
            let flight=min(Float(floors-1),floor((height-step)/Self.rise))
            return max(0,flight*Self.rise+step)
        }
        return min(roof,max(0,floor(height/Self.rise)*Self.rise))
    }
}
extension Island {
    func house(_ p:P,margin:Float=0)->Building? {
        buildings.first{$0.contains(p,margin:margin)}
    }
    private func towerTrim(_ facade:Int)->Int {
        switch facade {
        case 0xffa15a:return 0x97442e
        case 0x51bcd4:return 0x185382
        case 0xf87265:return 0x8b3149
        case 0x9187dd:return 0x463678
        case 0x39bc9e:return 0x136352
        default:return 0x24607a
        }
    }
    mutating func building(_ p:P,_ n:Int,_ c:Int,front:P,use:Building.Use = .home){
        let house=Building(center:p,floors:n,front:front,furnitureStart:furniture.count,use:use)
        buildings.append(house)
        for level in 0..<n {
            for (kind,offset) in house.layout {
                furniture.append(Furnishing(room:house,offset:offset,kind:kind,base:Float(level)*Building.rise,back:offset.y>0 ? 1:-1))
            }
        }
        let trimColor=c==0xffda96 ? 0x157a72:c==0x8ae3cb ? 0xb53e54:c==0xff9981 ? 0x3755a2:0x9b4429
        let dark=0x243b59, ivory=0xffeed1, accent=use == .church ? 0x365168:n==1 ? trimColor:towerTrim(c)
        func block(_ x:Float,_ y:Float,_ z:Float,_ w:Float,_ h:Float,_ d:Float,_ color:Int,_ material:Float=0)->Box {
            Box(house.point(P(x,z)),y,front.x==0 ? w:d,h,front.x==0 ? d:w,color,material:material,landscape:color==0x687692 ? .roof:.fixed)
        }
        if use == .warehouse {
            let depth=house.halfDepth, lengthZ=depth*2
            let steel=0x41576a, yellow=0xf7ac23
            blocks.append(block(0,0.008,0,11.6,0.016,lengthZ,0x9da4ab))
            blocks.append(block(0,4.4,0,11.8,0.2,lengthZ,steel))
            for bay in house.lightBays {
                blocks.append(block(-1,Building.rise-Building.lightInset,bay,2.6,0.08,0.68,0xfff5ba,7))
            }
            for side:Float in [-1,1] {
                blocks.append(block(side*5.85,2.25,0,0.3,4.5,lengthZ,c))
                for i in -4...4 {
                    let z=Float(i)*4
                    blocks.append(block(side*5.96,2.25,z,0.32,4.5,0.22,steel))
                    if i<4 {
                        blocks.append(block(side*5.86,3.35,z+2,0.36,1.1,3.4,steel))
                        blocks.append(block(side*5.86,3.35,z+2,0.42,0.87,3.15,0x7ac5da,5))
                    }
                }
                for end in house.doorEnds {
                    blocks.append(block(side*3.675,2.25,end*(depth-0.15),4.05,4.5,0.3,c))
                    for i in 0..<10 {
                        blocks.append(block(side*1.86,0.19+Float(i)*0.38,end*(depth+0.15),0.4,0.38,0.4,i%2==0 ? dark:yellow))
                    }
                }
                blocks.append(block(0,4.1,side*(depth-0.15),3.3,0.8,0.3,c))
                blocks.append(block(0,3.85,side*(depth+1),9,0.23,2.5,yellow))
                for row in 0..<16 {
                    let t=Float(row)/16
                    blocks.append(block(0,4.5+3*(t+1/32),side*(depth-0.15),12*(1-t),3/16,0.3,c))
                }
                // Rotate the steel panels around the longitudinal ridge.
                let pitch=side*atan2(Float(3),6.5)
                let yaw=atan2(-house.across.x,house.across.y)
                let mid=house.point(P(side*3.25,0))
                blocks.append(Box(mid,6,lengthZ+1.2,0.34,length(P(6.5,3)),steel,yaw,pitch:pitch,landscape:.roof))
                for i in -8...8 {
                    let seam=mid+house.front*Float(i*2)
                    blocks.append(Box(seam,6.17,0.12,0.12,7.15,0x8196a3,yaw,pitch:pitch,landscape:.roof))
                }
            }
            blocks.append(block(0,7.55,0,0.54,0.34,lengthZ+1.3,dark))
            return
        }
        blocks.append(block(0,0.008,0,11.6,0.016,11.6,0xe7c596))
        // Continuous exterior walls hide slab edges, including beside the stair opening.
        let wallHeight=house.roof
        let doorwayHeight=Building.rise-0.8
        for sign:Float in [-1,1] {
            blocks.append(block(sign*5.85,wallHeight/2,0,0.3,wallHeight,12,c))
            blocks.append(block(sign*3.675,wallHeight/2,5.85,4.05,wallHeight,0.3,c))
        }
        blocks.append(block(0,wallHeight/2,-5.85,11.4,wallHeight,0.3,c))
        blocks.append(block(0,(wallHeight+doorwayHeight)/2,5.85,3.3,wallHeight-doorwayHeight,0.3,c))
        // Stop stone and trim inside the posts. Their faces used to coincide at 6.13.
        let postCenter:Float=5.95, postWidth:Float=0.44
        let trimEnd=postCenter-postWidth/2+0.02
        for floor in 0..<n {
            let y=Float(floor)*Building.rise
            let top=y+Building.rise
            let deck=floor==n-1 ? 0x687692:0xe7c596
            // A continuous floor except for the stairwell.
            // Overlap the inside of the wall by 0.05 without reaching its outer face.
            if house.roofAccessible {
                blocks.append(block(-1.675,top-0.1,0,8.15,0.2,11.5,deck))
            } else {
                blocks.append(block(0,top-0.1,0,11.5,0.2,11.5,ivory))
            }
            for sign:Float in [-1,1] {
                if house.roofAccessible {blocks.append(block(4.075,top-0.1,sign*4.375,3.35,0.2,2.75,deck))}
                blocks.append(block(0,top-0.1,sign*6,trimEnd*2,0.28,0.12,ivory))
                blocks.append(block(sign*6,top-0.1,0,0.12,0.28,trimEnd*2,ivory))
                for pane:Float in [-3.6,3.6] {
                    blocks.append(block(pane,y+2.2,sign*5.86,2.6,2.24,0.38,dark))
                    blocks.append(block(pane,y+2.2,sign*5.86,2.31,1.94,0.42,0x3fa3cd,5))
                    blocks.append(block(sign*5.86,y+2.2,pane,0.39,2.24,2.6,dark))
                    blocks.append(block(sign*5.86,y+2.2,pane,0.43,1.94,2.31,0x3fa3cd,5))
                }
            }
            for i in 0..<18 where house.roofAccessible {
                let z=3-(Float(i)+0.5)/3
                let tread=y+(Float(i)+0.5)*0.25
                blocks.append(block(4.05,tread-0.125,z,3.3,0.25,1/3,0x995433))
                blocks.append(block(4.05,tread-0.022,z+0.143,3.3,0.048,0.05,0xffca51,4))
            }
            blocks.append(block(Building.lightOffset.x,top-Building.lightInset,Building.lightOffset.y,2.6,0.08,0.68,0xfff5ba,7))
            if use == .church {
                blocks.append(block(0,0.035,0,2.5,0.04,11.3,0x963747))
                blocks.append(block(0,2.55,-5.59,0.31,2.6,0.2,0xe6b454))
                blocks.append(block(0,3,-5.59,1.6,0.31,0.2,0xe6b454))
                continue
            }
            // Match each landing to a colour and a count of illuminated floor markers.
            let trim=[0x007f83,0xe06439,0x425cbc,0x9a4cb3,0x278158,0xc24763][floor%6]
            blocks.append(block(-1,y+0.025,0,2.9,0.024,8.6,trim))
            for side:Float in [-1,1] {
                blocks.append(block(-1+side*1.3,y+0.045,0,0.07,0.015,8.4,ivory))
                blocks.append(block(side*3.6,y+1.06,6.12,3,0.15,0.34,ivory))
                blocks.append(block(side*3.6,y+2.2,6.08,0.1,2,0.08,dark))
            }
            blocks.append(block(0,y+2.1,-5.64,3.5,1.3,0.1,trim))
            for mark in 0...floor {
                let x=Float(mark)*0.45-Float(floor)*0.225
                blocks.append(block(x,y+2.1,-5.56,0.21,0.72,0.08,ivory,4))
            }
            // Framed coastal murals on the solid rear wall.
            blocks.append(block(-3.8,y+2.1,-5.61,2.84,2.16,0.12,dark))
            blocks.append(block(-3.8,y+2.1,-5.53,2.58,1.91,0.06,0x75d6ff))
            blocks.append(block(-3.8,y+1.48,-5.48,2.58,0.67,0.05,0x1686ab))
            blocks.append(block(-4.48,y+2.54,-5.48,0.56,0.56,0.05,0xffd15a,4))
            blocks.append(block(-3.27,y+1.89,-5.43,1.36,0.33,0.06,0x287859))
            // Bright arrows on the landing point towards the stairs.
            for j in -2...2 where house.roofAccessible {
                blocks.append(block(1.6-abs(Float(j))*0.25,y+0.035,4+Float(j)*0.27,0.3,0.03,0.28,0x008964))
            }
        }
        // Shallow facade pieces stay outside the floor plan and clear of the door.
        let stone=n==1 ? 0x947668:0x50627a
        for side:Float in [-1,1] {
            blocks.append(block(side*(trimEnd+1.8)/2,0.31,6.06,trimEnd-1.8,0.62,0.14,stone))
            blocks.append(block(side*6.06,0.31,0,0.14,0.62,trimEnd*2,stone))
            blocks.append(block(side*1.76,1.78,6.08,0.22,3.54,0.16,ivory))
            blocks.append(block(side*1.76,0.28,6.11,0.32,0.56,0.24,accent))
            for end:Float in [-1,1] {
                blocks.append(block(side*postCenter,wallHeight/2,end*postCenter,postWidth,wallHeight,postWidth,ivory))
            }
            // Rainwater pipes and metal collars on the back corners.
            blocks.append(block(side*5.5,house.roof/2,-6.16,0.15,house.roof,0.16,dark))
            blocks.append(block(side*5.5,0.26,-6.27,0.2,0.21,0.42,dark))
            for floor in 0..<n {
                let y=Float(floor)*Building.rise
                blocks.append(block(side*5.5,y+3.84,-6.16,0.23,0.15,0.22,stone))
            }
        }
        blocks.append(block(0,0.31,-6.06,trimEnd*2,0.62,0.14,stone))
        if use == .shop {
            // Shopping bag sign on the gable.
            blocks.append(block(0,5,6.16,2.5,1.86,0.24,0x137668))
            blocks.append(block(0,5.38,6.31,0.66,0.56,0.1,ivory))
            blocks.append(block(0,5.34,6.38,0.39,0.39,0.08,0x137668))
            blocks.append(block(0,4.8,6.41,1.18,0.91,0.1,0xffcd42))
        }
        if house.office {
            // A brass briefcase on a navy plaque above the striped canopy.
            blocks.append(block(0,4.38,6.18,1.65,1.03,0.16,dark))
            blocks.append(block(0,4.34,6.3,1.12,0.58,0.1,0xffbd40))
            blocks.append(block(0,4.68,6.29,0.48,0.19,0.08,0xffbd40))
            blocks.append(block(0,4.65,6.34,0.31,0.08,0.04,dark))
            blocks.append(block(0,4.4,6.36,1.12,0.05,0.04,0x924d1e))
            blocks.append(block(0,4.38,6.4,0.16,0.14,0.06,ivory))
        }
        if n>1 {
            for side:Float in [-1,1] {
                // Warm wall sconces flank the striped entrance canopy.
                blocks.append(block(side*2,2.48,6.12,0.32,0.92,0.23,dark))
                blocks.append(block(side*2,2.48,6.27,0.21,0.63,0.15,0xffd989,7))
                blocks.append(block(side*2,2.91,6.22,0.44,0.1,0.4,accent))
                for end:Float in [-1,1] {
                    blocks.append(block(side*3.6,house.roof-0.47,end*6.12,4.4,0.22,0.29,accent))
                }
            }
            // Illustrated travel posters between street-facing side windows.
            let side:Float=nearStreet(p+house.across*12,1) ? 1:-1
            let coast=(n+Int(abs(p.x)/8))%2==0
            func poster(_ x:Float,_ y:Float,_ w:Float,_ h:Float,_ depth:Float,_ paint:Int){
                blocks.append(block(side*depth,y,x,0.035,h,w,paint))
            }
            poster(0,2.06,1.94,2.7,6.03,dark)
            poster(0,2.06,1.81,2.56,6.06,ivory)
            poster(0,2.27,1.6,1.91,6.09,coast ? 0xf58c64:0x56c2ce)
            poster(-0.39,2.86,0.46,0.46,6.12,0xffde65)
            poster(0,1.56,1.6,0.49,6.13,coast ? 0x176897:0x488444)
            if coast {
                poster(0.1,1.89,1.14,0.19,6.16,ivory)
                poster(0.04,2.41,0.07,0.94,6.16,dark)
                for j in 0..<5 {
                    let width=0.49-Float(j)*0.09
                    poster(0.1+width/2,2.1+Float(j)*0.16,width,0.16,6.17,ivory)
                }
            } else {
                poster(0.14,1.92,0.15,0.67,6.16,0x703e29)
                for j in 0..<4 {
                    poster(0.14,2.09+Float(j)*0.25,1.2-Float(j)*0.28,0.25,6.19,0x125c4a)
                }
            }
            poster(0,1.14,1.24,0.1,6.1,dark)
            poster(0,0.95,0.82,0.07,6.1,accent)
            // Alternate French balcony rails and projecting window hoods.
            for floor in 0..<n {
                let y=Float(floor)*Building.rise
                for side:Float in [-1,1] {
                    let x=side*3.6
                    blocks.append(block(x,y+2.72,6.11,2.36,0.09,0.09,dark))
                    blocks.append(block(x,y+1.06,-6.11,2.94,0.16,0.28,ivory))
                    for end:Float in [-1,1] {
                        blocks.append(block(side*6.12,y+1.06,end*3.6,0.32,0.16,2.94,ivory))
                        blocks.append(block(side*6.11,y+2.2,end*3.6,0.08,2,0.1,dark))
                    }
                    if floor%2==1 {
                        blocks.append(block(x,y+0.97,6.23,3.04,0.19,0.52,accent))
                        for height:Float in [1.17,1.91] {
                            blocks.append(block(x,y+height,6.44,2.9,0.09,0.09,dark))
                        }
                        for i in -4...4 {
                            blocks.append(block(x+Float(i)*0.35,y+1.48,6.44,0.064,0.86,0.065,dark))
                        }
                        for edge:Float in [-1,1] {
                            blocks.append(block(x+edge*1.4,y+1.91,6.23,0.09,0.09,0.45,dark))
                        }
                    } else {
                        blocks.append(block(x,y+3.45,6.17,2.95,0.17,0.4,accent))
                    }
                }
            }
        }
        if n==1 {
            // Dress the street front and both sides so the market also has window gardens.
            for face in [P(0,1),P(-1,0),P(1,0)] {
                func detail(_ x:Float,_ y:Float,_ z:Float,_ w:Float,_ h:Float,_ d:Float,_ color:Int){
                    let at=face*z+P(face.y,-face.x)*x
                    blocks.append(block(at.x,y,at.y,face.x==0 ? w:d,h,face.x==0 ? d:w,color))
                }
                for pane:Float in [-3.6,3.6] {
                    if use == .church {
                        for i in -1...1 {
                            let paint=[0x3482cc,0xf7c553,0xc94462][i+1]
                            detail(pane+Float(i)*0.69,2.19,6.11,0.61,1.86,0.1,paint)
                            detail(pane+Float(i)*0.69,2.19,5.59,0.61,1.86,0.1,paint)
                        }
                        detail(pane,2.2,6.19,2.25,0.1,0.1,dark)
                        continue
                    }
                    for edge:Float in [-1,1] {
                        let shutter=pane+edge*1.58
                        detail(shutter,2.2,6.08,0.52,2.09,0.14,accent)
                        for h:Float in [1.46,2.94] {detail(shutter,h,6.16,0.47,0.095,0.055,ivory)}
                    }
                    detail(pane,2.46,6.1,2.34,0.08,0.09,ivory)
                    detail(pane,2.2,6.11,0.085,1.92,0.1,ivory)
                    detail(pane,1.03,6.21,2.56,0.37,0.47,0x944929)
                    detail(pane,1.21,6.21,2.64,0.1,0.54,0xe99057)
                    detail(pane,1.33,6.21,2.37,0.19,0.42,0x31804c)
                    for j in -2...2 {
                        let color=[0xff6482,0xffd049,0xfff7db,0xff8042,0xff6494][j+2]
                        detail(pane+Float(j)*0.46,j%2==0 ? 1.52:1.43,6.29,0.24,0.22,0.26,color)
                    }
                }
            }
            for side:Float in [-1,1] {
                blocks.append(block(side*1.94,2.92,6.27,0.36,0.62,0.4,dark))
                blocks.append(block(side*1.94,2.93,6.31,0.38,0.4,0.43,0xffdf88,7))
                blocks.append(block(0,4.14,side*6.14,12.46,0.18,0.36,ivory))
                blocks.append(block(side*6.14,4.14,0,0.36,0.18,12.12,ivory))
            }
            // The gable ridge runs from the front door to the rear wall.
            let run:Float=6.55,rise:Float=3.15,eave=house.roof
            let pitch=atan2(rise,run),slope=length(P(run,rise))
            let yaw=atan2(-house.across.x,house.across.y)
            for side:Float in [-1,1] {
                let mid=house.point(P(side*run/2,0))
                blocks.append(Box(mid,eave+rise/2,13.2,0.34,slope,accent,yaw,pitch:side*pitch,landscape:.roof))
                blocks.append(block(side*run,eave,0,0.18,0.37,13.34,ivory))
                for end:Float in [-1,1] {
                    blocks.append(Box(house.point(P(side*run/2,end*6.6)),eave+rise/2,0.2,0.43,slope,ivory,yaw,pitch:side*pitch))
                }
                // Taper the siding under the two slopes, closing both gable ends.
                for row in 0..<16 {
                    let t=Float(row)/16
                    blocks.append(block(0,eave+rise*(t+1/32),side*5.85,min(12,2*run*(1-t)),rise/16,0.3,c))
                }
                for row in 1..<8 {
                    let t=Float(row)/8
                    blocks.append(Box(house.point(P(side*run*t,0)),eave+rise*(1-t)+0.19,13.16,0.08,0.12,accent,yaw,pitch:side*pitch,landscape:.roof))
                }
            }
            blocks.append(block(0,eave+rise+0.1,0,0.52,0.3,13.5,dark))
            if use == .church {
                // Bell tower above the entrance, with an open lantern and slate spire.
                blocks.append(block(0,6.85,4.6,3.7,4.7,3.7,c))
                blocks.append(block(0,9.2,4.6,4.2,0.36,4.2,ivory))
                for x:Float in [-1.58,1.58] {
                    for z:Float in [3.02,6.18] {blocks.append(block(x,10.49,z,0.48,2.3,0.48,c))}
                }
                blocks.append(block(0,10.83,4.6,1.09,1.48,1.09,0xe7a930))
                blocks.append(block(0,10.07,4.6,1.59,0.32,1.59,0xffcf52))
                blocks.append(block(0,9.79,4.6,0.33,0.38,0.33,dark))
                for i in 0..<15 {
                    let w=4.5-Float(i)*0.29
                    blocks.append(block(0,11.75+Float(i)*0.3,4.6,w,0.32,w,accent))
                }
                blocks.append(block(0,16.92,4.6,0.24,2,0.24,0xffcd51))
                blocks.append(block(0,17.25,4.6,1.25,0.23,0.23,0xffcd51))
                blocks.append(block(0,3.87,6.52,4.5,0.32,1.4,accent))
                return
            }
            blocks.append(block(-3.75,6.38,-4.3,0.95,2.3,0.78,0xa84b34))
            for y:Float in [6.6,7,7.4] {
                blocks.append(block(-3.75,y,-4.3,0.98,0.065,0.82,0xe5b783))
            }
            blocks.append(block(-3.75,7.56,-4.3,1.17,0.22,1,dark))
        }
        blocks.append(block(0,0.024,6.48,2.75,0.048,0.92,accent))
        for i in -4...4 {
            let stripe=i%2==0 ? accent:ivory
            blocks.append(block(Float(i)*0.5,3.68,6.37,0.5,0.22,1.24,stripe))
            blocks.append(block(Float(i)*0.5,3.47,6.94,0.49,0.24,0.1,stripe))
            blocks.append(block(Float(i)*0.5,3.32,6.94,0.34,0.07,0.1,stripe))
        }
        for side:Float in [-1,1] where house.roofAccessible {
            blocks.append(block(0,house.roof+0.3,side*5.88,12,0.6,0.24,accent))
            blocks.append(block(side*5.88,house.roof+0.3,0,0.24,0.6,12,accent))
        }
    }
}
extension Game {
    var feet:Float {ground+jumpHeight}
    func jump(){
        guard mode == .play, !underground, !(Lighthouse.near(pos) && ground>0 && ground<Lighthouse.top), !swimming, !climbingOut, ride==nil, jumpHeight==0, verticalSpeed==0 else{return}
        pierJump=world.onPier(pos) && pos.y>Island.pierEnd-2 && forward.y>0.5
        verticalSpeed=Tuning.Player.jumpSpeed
    }
    func walk(_ origin:P,_ displacement:P,_ base:Float,_ lift:Float=0,avoidingFurniture:Bool=false,player:Bool=false,pushing:Bool=false)->(P,Float) {
        var p=origin, floorY=base
        let steps=max(1,Int(ceil(length(displacement)/0.22)))
        let delta=displacement/Float(steps)
        for _ in 0..<steps {
            for v in [P(delta.x,0),P(0,delta.y)] where v != .zero {
                let next=p+v
                if (player || avoidingFurniture) && world.traffic.contains(where:{floorY+lift<$0.height && $0.overlaps(next)}) {continue}
                if (player || avoidingFurniture) && Lighthouse.near(next) {
                    if floorY==0 && lift>2 && !Lighthouse.near(p) {continue}
                    guard let y=Lighthouse.surface(next,from:floorY,lift:lift) else{continue}
                    floorY=y
                    p=next
                    continue
                }
                // Keep parachutes outside the closed cottage roof and its overhang.
                if player && lift>2,let home=world.house(next,margin:0.95),!home.roofAccessible {continue}
                let swimmer=(player || avoidingFurniture) && (abs(next.y-20)<11 || length_squared(next)>90*90)
                if swimmer && !world.canSwimStep(from:p,to:next,jumping:player && (lift>0 || verticalSpeed>0)) {continue}
                if swimmer ? world.solidObstacle(next,0.45,floorY+lift,allowOcean:true) : world.blocked(next,0.45,floorY+lift) {
                    // An avatar landing on a parapet must be able to step back inside.
                    guard let home=world.house(p,margin:0.46), floorY==home.roof,
                          home.solid(p,0.45,home.roof),
                          length(next-home.center)<length(p-home.center) else {continue}
                }
                if let house=world.house(next) {
                    if avoidingFurniture && !pushing && world.furnitureBlocks(house,p,next,floorY) {continue}
                    // Above the parapet, a falling player is clear of every flight.
                    if floorY==0 && lift>=house.roof+0.72 {
                        p=next
                        continue
                    }
                    let y=house.surface(next,below:floorY+0.32)
                    if floorY-y>0.34 {continue}
                    // No entry underneath a flight from its high end.
                    let local=house.local(next)
                    if house.stair(local) && local.y<2.66 && y==0 {continue}
                    if player && lift<0.5 && !world.bumpFurniture(next,from:p,height:y,foes:foes,time:time) {continue}
                    floorY=y
                } else if floorY>0 && world.house(next,margin:0.46)==nil {
                    floorY=0
                }
                p=next
            }
        }
        return (p,floorY)
    }
    func advancePlayer(_ displacement:P,_ dt:Float) {
        landingTime=max(0,landingTime-dt)
        updateWaterMotion(dt)
        if climbingOut {return}
        if ladder != nil {climbLadder(dt);return}
        if underground {pos=Sewer.walk(pos,displacement);return}
        if let line=ride {advanceRide(line,dt);return}
        let previous=ground,origin=pos,wasSwimming=swimming
        var step=displacement
        if pierJump {step.y=max(step.y,4*dt)}
        (pos,ground)=walk(pos,step,ground,jumpHeight,player:true)
        if wasSwimming && !swimming && pos != origin {
            waterMotion=WaterMotion(exitDirection:normalize(pos-origin))
            return
        }
        if !wasSwimming && swimming && verticalSpeed==0 && previous==0 {
            verticalSpeed=4.5
        }
        if previous-ground>0.4 && world.house(pos)==nil {jumpHeight+=previous-ground}
        if verticalSpeed != 0 || jumpHeight>0 {
            verticalSpeed-=Tuning.Player.gravity*dt
            if ground==0 && jumpHeight>2 && verticalSpeed<0 {parachute=true}
            if parachute {
                verticalSpeed=max(-3,verticalSpeed)
            }
            jumpHeight=max(0,jumpHeight+verticalSpeed*dt)
            // A short jump onto the railing lands back inside the lookout.
            if ground==Lighthouse.top && Lighthouse.near(pos) && jumpHeight<=Lighthouse.railHeight && verticalSpeed<=0 {
                let inset=P(repeating:Lighthouse.deckLimit)
                pos=Lighthouse.center+clamp(pos-Lighthouse.center,min: -inset,max:inset)
            }
            // A player dropping from a building can land on a stopped car.
            if ground==0,let vehicle=world.traffic.first(where:{jumpHeight<=$0.height && $0.overlaps(pos)}) {
                jumpHeight=vehicle.height
                verticalSpeed=0;parachute=false
            }
            if parachute {
                if let roof=world.house(pos,margin:0.45),roof.roofAccessible,jumpHeight<=roof.roof+0.72 {
                    // Land inside the parapet so the wall cannot pin us against the stairwell.
                    let inset=P(repeating:5.2)
                    pos=roof.center+clamp(pos-roof.center,min: -inset,max:inset)
                    ground=roof.surface(pos,below:roof.roof)
                    jumpHeight=0
                }
            } else if let home=world.house(pos,margin:0.45),ground<home.roof {
                let limit:Float=home.contains(pos,margin:-0.8) ? 1.38:0.88
                if jumpHeight>limit {jumpHeight=limit;verticalSpeed=min(0,verticalSpeed)}
            }
            if jumpHeight==0 {
                verticalSpeed=0;parachute=false;pierJump=false
                if swimming {
                    landingTime=0
                    waterMotion=WaterMotion(exitDirection:nil)
                } else {landingTime=0.18}
            }
        }
    }
    // Finish crossing the parapet even if the player leaves during the climb.
    func advanceClimb(_ zombie:inout Zombie,_ travel:Float)->Bool {
        if zombie.lighthouseWall != nil {
            Lighthouse.scaleWall(&zombie,travel)
            return true
        }
        if ground==Lighthouse.top && Lighthouse.near(pos) && zombie.height==0 && zombie.recoil==0 {
            let local=zombie.pos-Lighthouse.center,edge=Lighthouse.extent(local)
            if edge>=3.85 && edge<10 && local.y<abs(local.x) {
                let normal=abs(local.x)>abs(local.y) ? P(local.x>0 ? 1:-1,0):P(0,-1)
                let target=Lighthouse.center+normal*3.95
                let delta=target-zombie.pos
                if length(delta)<0.05 {zombie.lighthouseWall=normal}
                else {zombie.pos=walk(zombie.pos,normalize(delta)*min(length(delta),travel),0,avoidingFurniture:true).0}
                return true
            }
        }
        if let (building,normal)=zombie.climb {
            let clearance=building.roof+0.8
            let remaining=dot(zombie.pos-building.center,normal)-5
            if remaining>0.001 {
                if zombie.height<clearance {
                    zombie.height=min(clearance,zombie.height+travel)
                } else {
                    zombie.pos-=normal*min(remaining,travel)
                }
            } else {
                zombie.height=max(building.roof,zombie.height-travel)
                if zombie.height==building.roof {zombie.climb=nil}
            }
            return true
        }
        guard world.bridgeTarget(from:zombie.pos,to:pos)==nil,ground>=Building.rise,ride==nil,zombie.height==0,zombie.recoil==0,
              let building=world.house(pos),building.roofAccessible,!building.contains(zombie.pos) else{return false}
        let d=zombie.pos-building.center
        let side=abs(d.x)>abs(d.y)
        let normal=side ? P(d.x<0 ? -1:1,0):P(0,d.y<0 ? -1:1)
        // Keep the landing clear of the stairwell and the front door.
        let offset=side ? P(0,d.y<0 ? -4:4):P(d.x<0 ? -4:4,0)
        let target=building.center+normal*6.5+offset
        let delta=target-zombie.pos
        let distance=length(delta)
        if distance<0.05 {
            zombie.climb=(building,normal)
            return true
        }
        let next=walk(zombie.pos,delta*(min(distance,travel)/distance),0,avoidingFurniture:true).0
        guard next != zombie.pos else{return false}
        zombie.pos=next
        return true
    }

    func pursuit(_ zombie:Zombie,pushing:Bool=false)->P {
        let pos=underground ? sewerAccess:self.pos
        if let target=Lighthouse.chase(zombie,to:pos,height:ground) {return target}
        let goal=world.house(pos)
        guard let b=world.house(zombie.pos) else {
            if let crossing=world.bridgeTarget(from:zombie.pos,to:pos) {return crossing}
            if let b=goal {
                let local=b.local(zombie.pos)
                if b.use == .warehouse {
                    let end:Float=local.y<0 ? -1:1
                    if abs(local.y)<b.halfDepth && abs(local.x)>5 {
                        return b.point(P(local.x<0 ? -7:7,end*(b.halfDepth+1.4)))
                    }
                    return b.point(P(0,end*(b.halfDepth+(abs(local.x)>0.65 ? 1.4:-1.7))))
                }
                if local.y<7 && abs(local.x)>5 {
                    return b.point(P(local.x<0 ? -7:7,7.4))
                }
                if local.y < -6 {return b.point(P(7,-7))}
                if abs(local.x)>0.65 {return b.point(P(0,7))}
                return b.point(P(0,4.3))
            }
            return pos
        }
        let here=b.local(zombie.pos)
        func approach(_ destination:P)->P {
            let goal=b.acrossLanding(here,destination)
            return pushing ? b.point(goal):world.route(b,here,goal,zombie.height)
        }
        let inside=goal?.center==b.center
        let exitEnd:Float=b.use == .warehouse && here.y<0 ? -1:1
        let target=inside ? b.local(pos):P(0,exitEnd*(b.halfDepth-1.7))
        let level=b.routeLevel(here,zombie.height)
        let destination=inside ? b.routeLevel(target,ground):0
        if level%2==1 {
            // Stay between the rails, even when the last tread is flush with the floor.
            if level==destination {return pos}
            return b.point(P(4,destination>level ? -4:4))
        }
        if level==destination {
            if !inside && abs(here.x)<0.65 && here.y*exitEnd>b.halfDepth-2.1 {return b.point(P(0,exitEnd*(b.halfDepth+1.4)))}
            return approach(target)
        }
        let side:Float=destination>level ? 1:-1
        if here.y*side>=3 && abs(here.x-4)<0.35 {
            return b.point(P(4,-4*side))
        }
        return approach(P(4,4*side))
    }
}

extension Building {
    // Even numbers are floors. Odd numbers are the connecting flights.
    func routeLevel(_ p:P,_ height:Float)->Int {
        if stair(p) {
            let flight=max(0,Int(ceil(height/Self.rise))-1)
            return 2*flight+1
        }
        return 2*Int(round(height/Self.rise))
    }
    func acrossLanding(_ from:P,_ to:P)->P {
        if !roofAccessible {return to}
        // The clear corridor runs to the left of the stairwell.
        if abs(from.y)>=3 && abs(to.y)>=3 && from.y*to.y>0 {return to}
        if from.x>=2.4 {
            return P(1,from.y>0 ? 4:-4)
        }
        if to.x>=2.4 {
            return P(1,to.y>0 ? 4:-4)
        }
        return to
    }
}

struct Furnishing {
    let room:Building
    var offset:P
    enum Kind {case table,chair,sofa,bookcase,bed,desk,swivelChair,files,printer,cargo,counter,pew}
    static let churchLayout:[(Kind,P)]=[
        (.pew,P(-3,2.5)),(.pew,P(3,2.5)),(.pew,P(-3,0)),
        (.pew,P(3,0)),(.pew,P(-3,-2.5)),(.pew,P(3,-2.5))
    ]
    static let shopLayout:[(Kind,P)]=[
        (.counter,P(-3,2)),(.table,P(2.4,2)),(.table,P(2.4,-1)),
        (.bookcase,P(-3,-5)),(.bookcase,P(0,-5)),(.bookcase,P(3,-5))
    ]
    static let warehouseLayout:[(Kind,P)]=[
        (.cargo,P(-3,11)),(.cargo,P(-3,0)),(.cargo,P(-3,-10)),
        (.cargo,P(3,9)),(.cargo,P(3,-2)),(.cargo,P(3,-12))
    ]
    static let officeLayout:[(Kind,P)]=[
        (.desk,P(-3,0)),(.swivelChair,P(-3,1.45)),
        (.desk,P(-3,-3.85)),(.swivelChair,P(-3,-2.4)),
        (.files,P(-4.55,4.86)),(.printer,P(-2.82,4.75))
    ]
    static let homeLayout:[(Kind,P)]=[
        (.table,P(-3,0)),(.chair,P(-3,-1.65)),(.chair,P(-3,1.65)),
        (.sofa,P(-3.75,4.55)),(.bookcase,P(-4.25,-4.95)),(.bed,P(-1.25,-4.1))
    ]
    let kind:Kind,base:Float,back:Float
    var position:P {room.point(offset)}
    var fall=P.zero
    var fellAt:Float=0
    var canTip:Bool {fall == .zero && (kind == .chair || kind == .swivelChair)}
    var halfHeight:Float {kind == .chair ? 0.6925:0.81}
    var half:P {
        if fall.x != 0 {return P(halfHeight,uprightHalf.y)}
        if fall.y != 0 {return P(uprightHalf.x,halfHeight)}
        return uprightHalf
    }
    var uprightHalf:P {
        switch kind {
        case .pew:return P(1.55,0.46)
        case .cargo:return P(1.1,1.1)
        case .counter:return P(1.4,0.6)
        case .desk:return P(1.21,0.62)
        case .swivelChair:return P(0.49,0.48)
        case .files:return P(0.56,0.48)
        case .printer:return P(0.68,0.55)
        case .table:return P(0.86,0.61)
        case .chair:return P(0.42,0.42)
        case .sofa:return P(1.38,0.61)
        case .bookcase:return P(0.95,0.34)
        case .bed:return P(0.9,1.24)
        }
    }
    // Clip a movement segment against the footprint plus zombie clearance.
    func blocks(_ a:P,_ b:P)->Bool {
        var lo:Float=0,hi:Float=1
        let extent=half+P(repeating:0.42),start=a-offset,v=b-a
        for axis in 0...1 {
            if abs(v[axis])<0.00001 {
                if abs(start[axis])>extent[axis] {return false}
            } else {
                let mid = -start[axis]/v[axis],span=extent[axis]/abs(v[axis])
                lo=max(lo,mid-span);hi=min(hi,mid+span)
                if lo>hi {return false}
            }
        }
        return true
    }
    func draw(into boxes:inout [Box],time:Float){
        let table=kind == .table
        let w=uprightHalf.x*2,d=uprightHalf.y*2
        let progress=min(1,max(0,(time-fellAt)/0.35))
        let tilt=progress*progress*Float.pi/2
        let axis=room.vector(fall)
        let yaw=atan2(-axis.x,axis.y)
        let h:Float=table ? 1.02:0.56
        let wood=0x88452a, fabric=0x168a91
        func part(_ x:Float,_ y:Float,_ z:Float,_ width:Float,_ height:Float,_ depth:Float,_ color:Int){
            if fall != .zero {
                // Rotate the complete chair in the vertical plane of the fall.
                // Keep its lowest edge on this floor throughout the rotation.
                let along=dot(P(x,z),fall)
                let extent=abs(dot(uprightHalf,fall))
                let shift=along*(cos(tilt)-1)+(y-extent)*sin(tilt)+extent-halfHeight
                let p=room.point(offset+P(x,z)+fall*shift)
                let elevation=base+y*cos(tilt)+(extent-along)*sin(tilt)
                let sideways=fall.x != 0
                boxes.append(Box(p,elevation,sideways ? depth:width,height,sideways ? width:depth,color,yaw,radius:0.035,pitch:tilt))
                return
            }
            let p=room.point(offset+P(x,z))
            let swap=room.front.x != 0
            boxes.append(Box(p,base+y,swap ? depth:width,height,swap ? width:depth,color,radius:0.035))
        }
        let graphite=0x273549,steel=0x889daf,paper=0xf7f6e8
        switch kind {
        case .pew:
            part(0,0.52,0,w,0.16,d,wood)
            part(0,0.91,0.37,w,0.86,0.16,wood)
            for side:Float in [-1,1] {part(side*1.42,0.39,0,0.19,0.78,d,wood)}
            return
        case .cargo:
            part(0,1,0,w,2,d,0xc28a50)
            for side:Float in [-1,1] {
                part(side*0.71,1,0,0.14,2.04,d+0.04,graphite)
                part(0,1.42,side*1.11,0.67,0.41,0.04,paper)
            }
        case .counter:
            part(0,0.55,0,w,1.1,d,0x137668)
            part(0,1.14,0,w,0.1,d,wood)
            part(-0.7,1.36,0,0.69,0.37,0.58,steel)
            part(-0.7,1.63,0,0.57,0.21,0.22,graphite)
            part(-0.7,1.63,0.12,0.43,0.13,0.04,0x65ebad)
        case .desk:
            // The monitor, mouse and keyboard travel with the desk.
            part(0,1,0,w,0.13,d,0xe9bd81)
            for sign:Float in [-1,1] {
                part(sign*1.07,0.48,0,0.12,0.95,1.04,graphite)
            }
            part(0,1.11,-0.23,0.61,0.08,0.34,graphite)
            part(0,1.27,-0.28,0.13,0.33,0.1,steel)
            part(0,1.69,-0.28,1.35,0.78,0.12,graphite)
            part(0,1.7,-0.205,1.22,0.64,0.05,0x287eb9)
            part(-0.42,1.7,-0.17,0.24,0.52,0.03,0x83e4dc)
            for i in 0..<3 {
                part(0.11,1.86-Float(i)*0.15,-0.17,0.65,0.065,0.03,paper)
            }
            part(0,1.1,0.31,1.02,0.07,0.35,graphite)
            part(0.75,1.12,0.31,0.17,0.11,0.25,paper)
            return
        case .swivelChair:
            let upholstery=Int(base/Building.rise)%2==0 ? 0x237099:0x167b73
            part(0,0.17,0,0.86,0.09,0.13,graphite)
            part(0,0.17,0,0.13,0.09,0.86,graphite)
            for sign:Float in [-1,1] {
                part(sign*0.39,0.09,0,0.14,0.15,0.14,graphite)
                part(0,0.09,sign*0.39,0.14,0.15,0.14,graphite)
                part(sign*0.43,0.77,0.08,0.09,0.38,0.1,steel)
                part(sign*0.43,0.97,0,0.12,0.09,0.56,graphite)
            }
            part(0,0.39,0,0.16,0.44,0.16,steel)
            part(0,0.64,0,0.81,0.17,0.8,upholstery)
            part(0,1.13,0.38,0.82,0.98,0.17,graphite)
            part(0,1.17,0.27,0.73,0.77,0.09,upholstery)
            return
        case .files:
            part(0,1.01,0.06,w,2.02,0.84,graphite)
            for i in 0..<4 {
                let y=0.28+Float(i)*0.49
                part(0,y,-0.39,1.03,0.44,0.08,steel)
                part(0,y+0.08,-0.45,0.34,0.1,0.04,paper)
                part(0,y-0.07,-0.45,0.44,0.07,0.06,graphite)
            }
            return
        case .printer:
            part(0,0.55,0,w,1.1,d,steel)
            part(0,1.3,0.05,1.23,0.42,0.93,paper)
            part(0,1.53,0.06,1.25,0.1,0.94,graphite)
            part(0,1.31,-0.43,0.98,0.19,0.06,graphite)
            part(0,1.27,-0.48,0.75,0.04,0.14,paper)
            part(0,1.65,0.12,0.86,0.15,0.58,paper)
            part(0.43,1.46,-0.43,0.2,0.07,0.05,0x4afabc)
            return
        case .sofa:
            part(0,0.35,0,w,0.55,d,0x24385a)
            part(0,0.96,0.46,w,1.06,0.3,0x365b89)
            for sign:Float in [-1,1] {
                part(sign*1.24,0.76,0,0.28,0.55,d,0x365b89)
                part(sign*0.55,0.7,-0.14,1.07,0.22,0.89,0x6ea3bf)
            }
            return
        case .bed:
            part(0,0.29,0,w,0.5,d,wood)
            part(0,0.62,0,w,0.22,d,0xfff1d8)
            part(0,0.76,0.35,w,0.12,1.77,0xd76149)
            part(0,0.83,-0.85,1.38,0.22,0.52,0xfffafa)
            part(0,0.65,-1.17,w,1.3,0.14,wood)
            return
        case .bookcase:
            part(0,1.22,-0.06,w,2.44,0.55,wood)
            let colors=[0x257780,0xf4ac44,0xc74a3e,0x345488]
            for row in 0..<4 {
                let y=Float(row)*0.58+0.13
                part(0,y,0,w,0.09,d,0xd98b50)
                for i in 0..<5 {
                    let size:Float=(row+i)%2==0 ? 0.45:0.36
                    part(Float(i-2)*0.31,y+0.04+size/2,0.25,0.28,size,0.15,colors[(i+row)%4])
                }
            }
            return
        default:break
        }
        for x:Float in [-1,1] {
            for z:Float in [-1,1] {
                part(x*(w/2-0.11),h/2,z*(d/2-0.11),0.13,h,0.13,wood)
            }
        }
        part(0,h,0,w,0.16,d,table ? 0xe69a51:fabric)
        if !table {
            part(0,0.96,back*0.36,w,0.85,0.12,wood)
            part(0,1.08,back*0.29,0.69,0.45,0.1,fabric)
        }
    }
}

extension Island {
    @discardableResult
    mutating func bumpFurniture(_ actor:P,from previous:P,height:Float=0,foes:[Zombie]=[],time:Float=0,
                                pusher:Int?=nil,player:P?=nil)->Bool {
        guard let room=house(actor) else{return true}
        let p=room.local(actor),motion=p-room.local(previous)
        let indices=room.items(at:height)
        var changes=[(Int,Furnishing)]()
        for i in indices {
            let item=furniture[i],r=item.half
            let delta=item.offset-p
            let edge=delta-clamp(delta,min: -r,max:r)
            let gap=length(edge)
            guard gap<0.45 else{continue}
            // Allow escape after landing on a piece, and sliding along its edge.
            let old=delta+motion
            let previousGap=length(old-clamp(old,min: -r,max:r))
            if gap>=previousGap {continue}
            guard gap>0 else{return false}
            if item.kind == .pew {return false}
            var candidate=item
            let push=edge/gap*min(length(motion),0.45-gap)
            func fits(_ moved:Furnishing)->Bool {
                let c=moved.offset,r=moved.half
                guard abs(c.y)+r.y<room.halfDepth-0.4 && c.x-r.x > -5.6 && c.x+r.x<(room.use == .warehouse ? 5.6:2.2) else{return false}
                if (room.use == .warehouse ? abs(c.y):c.y)+r.y>room.halfDepth-2 && abs(c.x)<1.65+r.x {return false}
                if indices.contains(where:{ j in
                    let other=changes.first(where:{$0.0==j})?.1 ?? furniture[j],d=c-other.offset,bounds=r+other.half
                    return j != i && abs(d.x)<bounds.x && abs(d.y)<bounds.y
                }) {return false}
                if let player=player {
                    let delta=c-room.local(player)
                    if length(delta-clamp(delta,min: -r,max:r))<0.45 {return false}
                }
                return !foes.indices.contains{j in
                    let z=foes[j],q=room.local(z.pos)
                    return j != pusher && abs(z.height-height)<1 && moved.blocks(q,q)
                }
            }
            if item.canTip {
                // Prefer falling away from the impact. Beside a desk or wall
                // try either side, leaving the chair standing if none fits.
                let forward=abs(push.x)>abs(push.y) ? P(push.x>0 ? 1:-1,0):P(0,push.y>0 ? 1:-1)
                let side=P(-forward.y,forward.x)
                for direction in [forward,side,-side] {
                    var moved=item
                    moved.fall=direction
                    moved.fellAt=time
                    moved.offset+=push+direction*(moved.halfHeight-abs(dot(r,direction)))
                    let d=moved.offset-p
                    if length(d-clamp(d,min: -moved.half,max:moved.half))>=min(previousGap,0.45)-0.00001 && fits(moved) {
                        candidate=moved
                        break
                    }
                }
                if candidate.canTip {return false}
            } else {
                for step in [P(push.x,0),P(0,push.y)] where step != .zero {
                    var moved=candidate
                    moved.offset+=step
                    if fits(moved) {candidate=moved}
                }
            }
            let remaining=candidate.offset-p
            guard length(remaining-clamp(remaining,min: -candidate.half,max:candidate.half))>=min(previousGap,0.45)-0.00001 else{return false}
            changes.append((i,candidate))
        }
        // Commit only if every piece in contact can make room for this step.
        for (i,item) in changes {furniture[i]=item}
        return true
    }
    func furnitureBlocks(_ room:Building,_ a:P,_ b:P,_ height:Float)->Bool {
        let start=room.local(a),end=room.local(b)
        return room.items(at:height).contains{furniture[$0].blocks(start,end)}
    }

    // Search visible corners only when a piece obstructs the direct chase.
    func route(_ room:Building,_ start:P,_ goal:P,_ height:Float)->P {
        let pieces=furniture[room.items(at:height)]
        func clear(_ a:P,_ b:P)->Bool {!pieces.contains{$0.blocks(a,b)}}
        if clear(start,goal) {return room.point(goal)}
        var nodes=[start,goal]
        for piece in pieces {
            for sign in [P(1,1),P(-1,1),P(1,-1),P(-1,-1)] {
                let q=piece.offset+sign*(piece.half+P(repeating:0.53))
                if abs(q.x)<5.2 && abs(q.y)<room.halfDepth-0.8 && clear(q,q) {nodes.append(q)}
            }
        }
        return room.point(visibleWaypoint(nodes,clear:clear))
    }
}

// Shortest route through visible corners, with the start and goal first.
func visibleWaypoint(_ nodes:[P],clear:(P,P)->Bool)->P {
    var costs=Array(repeating:Float.infinity,count:nodes.count)
    var first=Array(repeating:0,count:nodes.count)
    var visited=Set<Int>()
    costs[0]=0
    while let i=nodes.indices.filter({!visited.contains($0)}).min(by:{costs[$0]<costs[$1]}),costs[i].isFinite {
        if i==1 {return nodes[first[i]]}
        visited.insert(i)
        for j in nodes.indices where !visited.contains(j) {
            let cost=costs[i]+length(nodes[j]-nodes[i])
            if cost<costs[j] && clear(nodes[i],nodes[j]) {
                costs[j]=cost
                first[j]=i==0 ? j:first[i]
            }
        }
    }
    return nodes[1]
}
