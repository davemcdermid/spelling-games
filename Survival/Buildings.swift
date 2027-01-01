import simd

struct Building {
    let center:P, floors:Int, front:P
    enum Use {case home,office,shop,warehouse,church,mansion}
    let furnitureStart:Int,use:Use
    var office:Bool {use == .office}
    func layout(at level:Int)->[(Furnishing.Kind,P)] {
        switch use {
        case .office:return Furnishing.officeLayout
        case .home:return Furnishing.homeLayout
        case .shop:return Furnishing.shopLayout
        case .mansion:return level==0 ? Mansion.reception:Mansion.bedrooms
        case .church:return Furnishing.churchLayout
        case .warehouse:return Furnishing.warehouseLayout
        }
    }
    func items(at height:Float)->Range<Int> {
        let floor=Int(round(height/storeyHeight))
        guard floor>=0 && floor<floors && abs(height-Float(floor)*storeyHeight)<0.1 else{return 0..<0}
        let first=furnitureStart+floor*layout(at:0).count
        return first..<(first+layout(at:floor).count)
    }
    // Cardinal axes keep the stair and doorway collision planes exact.
    var across:P {P(front.y,-front.x)}
    func vector(_ d:P)->P {across*d.x+front*d.y}
    func point(_ d:P)->P {center+vector(d)}
    func local(_ p:P)->P {let d=p-center;return P(dot(d,across),dot(d,front))}
    static let rise:Float=4.5
    var storeyHeight:Float {use == .mansion ? Mansion.rise:Self.rise}
    static let lightOffset=P(-1,0),lightInset:Float=0.24
    static let officeScale:Float=7.0/6
    var scale:Float {office ? Self.officeScale:1}
    var halfWidth:Float {use == .mansion ? 14:6*scale}
    var halfDepth:Float {use == .mansion ? 8:use == .church ? 10:use == .warehouse ? 16:halfWidth}
    var doorEnds:[Float] {use == .warehouse ? [-1,1]:[1]}
    var lightBays:[Float] {use == .church ? [-5,5]:use == .warehouse ? [-10,0,10]:[0]}
    var lightingCenters:[P] {
        if use == .mansion {return Mansion.lights.map(point)}
        var centers=lightBays.map{point(P(0,$0))}
        if use == .church {
            centers.append(center+P(-2,-6))
            centers.append(center+P(-2,6))
        }
        return centers
    }
    var roof:Float {Float(floors)*storeyHeight}
    func contains(_ p:P,margin:Float=0)->Bool {
        if use == .church {return Church.contains(p-center,margin)}
        let d=local(p)
        return abs(d.x)<halfWidth+margin && abs(d.y)<halfDepth+margin
    }
    var roofAccessible:Bool {floors>1 && use != .mansion}
    func stair(_ local:P)->Bool {floors>1 && !office && local.x>=2.4 && local.x<=5.8 && abs(local.y)<3}
    func solid(_ p:P,_ pad:Float,_ height:Float)->Bool {
        if use == .church {return Church.solid(p-center,pad,height)}
        let d=local(p)
        if height>=roof+0.72 {return false}
        if use == .mansion {
            if height>=storeyHeight && height<storeyHeight+1.3 && d.y < -7 && abs(d.x)<1.65-pad {return false}
            if Mansion.blocked(d,d,pad) {return true}
            if height>=storeyHeight && abs(d.x-4.1)<1.7+pad && abs(d.y-3)<0.08+pad {return true}
            if abs(d.y)<3 && abs(abs(d.x-4.1)-1.65)<0.07+pad {
                let tread=(3-d.y)*(storeyHeight/6)
                if height>=storeyHeight || height+2.4>=tread {return true}
            }
        }
        if abs(d.x)<halfWidth-0.3*scale-pad && abs(d.y)<halfDepth-0.3*scale-pad {return false}
        let door=height<1.1 && (use == .warehouse ? abs(d.y):d.y)>halfDepth-2 && abs(d.x)<1.65*scale-pad
        return !door
    }
    // Run a continuous slope through the centres of the visible treads.
    // Movement, camera height and shot calculations all use this surface.
    func surface(_ p:P,below height:Float)->Float {
        guard floors>1 else{return 0}
        let d=local(p)
        if stair(d) {
            let step=(3-d.y)*(storeyHeight/6)
            let flight=min(Float(roofAccessible ? floors-1:floors-2),floor((height-step)/storeyHeight))
            return max(0,flight*storeyHeight+step)
        }
        return min(roofAccessible ? roof:roof-storeyHeight,max(0,floor(height/storeyHeight)*storeyHeight))
    }
}
extension Island {
    func house(_ p:P,margin:Float=0)->Building? {
        buildings.first{$0.contains(p,margin:margin)}
    }
    // Only the upper storey extends over the garden path.
    func balcony(_ p:P,level:Float)->Building? {
        guard level==Mansion.rise,abs(p.y-mansionCenter.y)<=Mansion.railX,
              p.x>=mansionCenter.x+8,p.x<=mansionCenter.x+Mansion.railZ else{return nil}
        return buildings.first{$0.use == .mansion}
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
            for (kind,offset) in house.layout(at:level) {
                furniture.append(Furnishing(room:house,offset:offset,kind:kind,base:Float(level)*house.storeyHeight,back:offset.y>0 ? 1:-1))
            }
        }
        if use == .mansion {buildMansion(house,stone:c);return}
        if use == .church {buildChurch(house,stone:c);return}
        let trimColor=c==0xffda96 ? 0x157a72:c==0x8ae3cb ? 0xb53e54:c==0xff9981 ? 0x3755a2:0x9b4429
        let dark=0x243b59, ivory=0xffeed1, accent=n==1 ? trimColor:towerTrim(c)
        func block(_ x:Float,_ y:Float,_ z:Float,_ w:Float,_ h:Float,_ d:Float,_ color:Int,_ material:Float=0)->Box {
            let k=house.scale
            return Box(house.point(P(x,z)*k),y,(front.x==0 ? w:d)*k,h,(front.x==0 ? d:w)*k,color,material:material,landscape:color==0x687692 ? .roof:.fixed)
        }
        if use == .warehouse {
            let depth=house.halfDepth, lengthZ=depth*2
            let steel=0x41576a, yellow=0xf7ac23
            blocks.append(block(0,0.008,0,11.6,0.016,lengthZ-0.24,0x9da4ab))
            // Keep the ceiling ends buried in both gables, away from the facade.
            blocks.append(block(0,4.4,0,11.6,0.2,lengthZ-0.4,steel))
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
                let slope=length(P(6.5,3))
                blocks.append(Box(mid,6,lengthZ+1.2,0.34,slope,steel,yaw,pitch:pitch,landscape:.roof))
                // Raise ribs along the panel normal and stop short of the eaves and ridge.
                let rib=mid+house.across*(0.2*sin(pitch))
                for i in -8...8 {
                    let seam=rib+house.front*Float(i*2)
                    blocks.append(Box(seam,6+0.2*cos(pitch),0.12,0.14,slope-0.44,0x8196a3,yaw,pitch:pitch,landscape:.roof))
                }
            }
            blocks.append(block(0,7.59,0,0.64,0.4,lengthZ+1.4,dark))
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
            // A continuous floor except for the stairwell or lift shaft.
            // Overlap the inside of the wall by 0.05 without reaching its outer face.
            if house.roofAccessible {
                blocks.append(block(-1.675,top-0.1,0,8.15,0.2,11.5,deck))
            } else {
                blocks.append(block(0,top-0.1,0,11.5,0.2,11.5,ivory))
            }
            for sign:Float in [-1,1] {
                if house.roofAccessible {
                    let opening:Float=3
                    let depth=5.75-opening
                    blocks.append(block(4.075,top-0.1,sign*(opening+depth/2),3.35,0.2,depth,deck))
                }
                blocks.append(block(0,top-0.1,sign*6,trimEnd*2,0.28,0.12,ivory))
                blocks.append(block(sign*6,top-0.1,0,0.12,0.28,trimEnd*2,ivory))
                for pane:Float in [-3.6,3.6] {
                    blocks.append(block(pane,y+2.2,sign*5.86,2.6,2.24,0.38,dark))
                    blocks.append(block(pane,y+2.2,sign*5.86,2.31,1.94,0.42,0x3fa3cd,5))
                    blocks.append(block(sign*5.86,y+2.2,pane,0.39,2.24,2.6,dark))
                    blocks.append(block(sign*5.86,y+2.2,pane,0.43,1.94,2.31,0x3fa3cd,5))
                }
            }
            for i in 0..<18 where house.roofAccessible && !house.office {
                let z=3-(Float(i)+0.5)/3
                let tread=y+(Float(i)+0.5)*0.25
                blocks.append(block(4.05,tread-0.125,z,3.3,0.25,1/3,0x995433))
                blocks.append(block(4.05,tread-0.022,z+0.143,3.24,0.048,0.05,0xffca51,4))
            }
            blocks.append(block(Building.lightOffset.x/house.scale,top-Building.lightInset,Building.lightOffset.y,2.6,0.08,0.68,0xfff5ba,7))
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
            for j in -2...2 where house.roofAccessible && !house.office {
                blocks.append(block(1.6-abs(Float(j))*0.25,y+0.035,4+Float(j)*0.27,0.3,0.03,0.28,0x008964))
            }
        }
        // Shallow facade pieces stay outside the floor plan and clear of the door.
        let stone=n==1 ? 0x947668:0x50627a
        for side:Float in [-1,1] {
            blocks.append(block(side*(trimEnd+1.8)/2,0.31,6.06,trimEnd-1.8,0.62,0.14,stone))
            blocks.append(block(side*6.06,0.31,0,0.14,0.62,trimEnd*2,stone))
            blocks.append(block(side*1.76,1.78,6.08,0.22,3.54,0.16,ivory))
            blocks.append(block(side*1.76,0.28,6.14,0.32,0.56,0.24,accent))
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
            let shaft=house.roof+OfficeLift.shaftHeight
            for divider:Float in [-3,0,3] {
                blocks.append(block(4.05,shaft/2,divider,3.3,shaft,0.16,0x607791))
                blocks.append(block(2.39,shaft/2,divider,0.22,shaft,0.24,dark))
            }
            blocks.append(block(5.63,shaft/2,0,0.12,shaft,5.96,dark))
            blocks.append(block(4.04,shaft+OfficeLift.capThickness/2,0,3.56,OfficeLift.capThickness,6.34,dark))
            for floor in 0...n {
                let y=Float(floor)*Building.rise
                let header:Float=floor==n ? 1.16:1.4
                blocks.append(block(2.42,y+OfficeLift.header+header/2,0,0.19,header,5.94,dark))
                for lane in OfficeLift.lanes {
                    let z=lane/house.scale
                    blocks.append(block(2.47,y-0.045,z,0.18,0.14,2.7,0x607791))
                    blocks.append(block(1.94,y+0.032,z,0.49,0.05,2.72,0xffc442))
                    for i in -2...2 {
                        blocks.append(block(1.32-Float(abs(i))*0.16,y+0.035,z+Float(i)*0.2,0.21,0.04,0.22,0x008964))
                    }
                }
            }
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
                    for edge:Float in [-1,1] {
                        let shutter=pane+edge*1.58
                        detail(shutter,2.2,6.08,0.52,2.09,0.14,accent)
                        for h:Float in [1.46,2.94] {detail(shutter,h,6.16,0.47,0.095,0.055,ivory)}
                    }
                    detail(pane,2.46,6.1,2.34,0.08,0.09,ivory)
                    detail(pane,2.2,6.11,0.085,1.92,0.1,ivory)
                    detail(pane,1.03,6.21,2.56,0.37,0.47,0x944929)
                    detail(pane,1.21,6.21,2.64,0.1,0.54,0xe99057)
                    // Recess foliage behind the blooms on every face of the house.
                    detail(pane,1.33,6.18,2.37,0.19,0.36,0x31804c)
                    for j in -2...2 {
                        let color=[0xff6482,0xffd049,0xfff7db,0xff8042,0xff6494][j+2]
                        detail(pane+Float(j)*0.46,j%2==0 ? 1.52:1.43,6.32,0.24,0.22,0.26,color)
                    }
                }
            }
            for side:Float in [-1,1] {
                blocks.append(block(side*1.94,2.92,6.27,0.32,0.62,0.4,dark))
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
    // Keep the navigation floor at zero so the shore remains walkable.
    var feet:Float {
        guard ground==0 else{return ground+jumpHeight}
        let shore=swimming ? (waterMotion?.entryHeight ?? 0):world.beachHeight(pos)
        return jumpHeight+shore*(1-immersion)
    }
    func jump(){
        guard launchCount==0,!downed,mode == .play, !underground, !(Lighthouse.near(pos) && ground>0 && ground<Lighthouse.top), !swimming, !climbingOut, ride==nil else{return}
        if canFly {
            flightRemaining=2
            parachute=true
            verticalSpeed=3
            return
        }
        guard jumpHeight==0 && verticalSpeed==0 else{return}
        // Give Spring Boots enough clearance to jump onto the rooftop enclosure.
        if bag.powerUps.contains(.highJump),let b=world.house(pos),b.office,ground==b.roof,!b.inLift(b.local(pos)) {
            verticalSpeed=sqrt(2*Tuning.Player.gravity*(b.liftRoof-ground+0.7))
            return
        }
        pierJump=world.onPier(pos) && pos.y>Island.pierEnd-2 && forward.y>0.5
        verticalSpeed=Tuning.Player.jumpSpeed*(bag.powerUps.contains(.highJump) ? sqrt(2):1)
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
                if (player || avoidingFurniture) && (Stadium.blocked(next,0.45) || Stadium.onHeader(next)) {
                    if Stadium.hitsMast(next,pad:0.45) {continue}
                    let terrace=Stadium.terrace(next)
                    // Climb one row on foot. In flight, clear the riser before crossing it.
                    let reach=lift>0 ? base+lift : floorY+Stadium.rowRise
                    if Stadium.onHeader(next) && reach>=Stadium.gateTop {
                        floorY=Stadium.gateTop
                        p=next
                        continue
                    }
                    guard terrace<=reach+0.001 else{continue}
                    floorY=terrace
                    p=next
                    continue
                }
                // A powered launch must clear the roof before crossing a doorway.
                if player && flying && floorY==0,let room=world.house(next,margin:0.46),
                   lift<room.roof+0.72 {continue}
                // Airborne movement skips floor checks above the parapet, but
                // must still respect the solid sides of a rooftop lift.
                if floorY==0 && lift>0,let office=world.house(next,margin:OfficeLift.radius),
                   lift>=office.roof+0.72 && office.overlapsLiftHousing(next,feet:lift) {continue}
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
                if abs(next.y-20)<Island.bridgeReach && (player || avoidingFurniture) {
                    guard let deck=world.bridgeSurface(from:p,to:next,height:floorY,airborneFeet:player && lift>0 ? base+lift:nil) else{continue}
                    floorY=deck
                } else if let balcony=world.balcony(next,level:floorY) {
                    let d=balcony.local(next)
                    if lift<Mansion.railHeight && (abs(d.x)>Mansion.railX-0.55 || -d.y>Mansion.railZ-0.55) {continue}
                } else if let house=world.house(next) {
                    if avoidingFurniture && !pushing && world.furnitureBlocks(house,p,next,floorY) {continue}
                    // Above the parapet, a falling player is clear of every flight.
                    if (floorY==0 && lift>=house.roof+0.72) ||
                        (house.office && floorY>=house.roof && floorY+lift>=house.liftRoof) {
                        p=next
                        continue
                    }
                    let local=house.local(next)
                    let y:Float
                    if house.office {
                        guard let level=house.liftStep(from:house.local(p),to:local,level:floorY,time:time,jump:lift) else{continue}
                        y=level
                    } else {
                        y=house.surface(next,below:floorY+0.32)
                    }
                    if floorY-y>0.34 {continue}
                    // No entry underneath a flight from its high end.
                    if house.stair(local) && local.y<2.66 && y==0 {
                        // Enough clearance to walk beneath the upper end of the open flight.
                        if house.use != .mansion || local.y > -0.5 {continue}
                    }
                    if player && lift<0.5 && !world.bumpFurniture(next,from:p,height:y,foes:foes,time:time) {continue}
                    floorY=y
                } else if floorY>0 && world.house(next,margin:0.46)==nil {
                    floorY=0
                }
                p=next
            }
        }
        if let b=world.house(p),b.office,floorY==b.liftRoof,!b.overLift(p) {
            floorY=b.roof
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
        if previous != ground && jumpHeight>0 && (abs(origin.y-20)<Island.bridgeReach || abs(pos.y-20)<Island.bridgeReach)
           && Island.bridgeX.contains(where:{abs(origin.x-$0)<4 || abs(pos.x-$0)<4}) {
            jumpHeight=max(0,previous+jumpHeight-ground)
        } else if previous != ground && Stadium.near(origin) && (Stadium.terrace(origin)>0 || Stadium.terrace(pos)>0 || Stadium.onHeader(origin) || Stadium.onHeader(pos)) {
            // Changing the supporting row must not add height to a jump.
            if jumpHeight>0 || previous-ground>Stadium.rowRise+0.001 {
                jumpHeight=max(0,previous+jumpHeight-ground)
            }
        } else if previous-ground>0.4 && (world.house(pos)==nil || previous==world.house(origin)?.liftRoof) {
            jumpHeight+=previous-ground
        }
        if wasSwimming && !swimming && pos != origin {
            waterMotion=WaterMotion(exitDirection:normalize(pos-origin))
            return
        }
        if !wasSwimming && swimming && verticalSpeed==0 && previous==0 {
            verticalSpeed=4.5
        }
        if verticalSpeed != 0 || jumpHeight>0 {
            // Use the deployed wings during powered ascent, then glide down.
            let powered=flying ? min(dt,flightRemaining):0
            flightRemaining=max(0,flightRemaining-dt)
            verticalSpeed-=Tuning.Player.gravity*(dt-powered)
            if ground==0 && jumpHeight>2 && verticalSpeed<0 {parachute=true}
            if parachute {
                verticalSpeed=max(-Tuning.Player.descentSpeed,verticalSpeed)
            }
            let previousFeet=ground+jumpHeight
            jumpHeight=max(0,jumpHeight+verticalSpeed*dt)
            if verticalSpeed<=0 && jumpHeight<=Mansion.railHeight,let house=world.balcony(pos,level:ground) {
                let d=house.local(pos),limit=Mansion.railX-0.56
                pos=house.point(P(min(limit,max(-limit,d.x)),max(0.56-Mansion.railZ,d.y)))
            }
            if ground>0 && verticalSpeed<=0 && jumpHeight<=1.35 && abs(pos.y-20)<Island.bridgeReach,
               let x=Island.bridgeX.first(where:{abs(pos.x-$0)<4}) {
                pos.x=x+max(-2.65,min(2.65,pos.x-x))
            }
            // A short jump onto the railing lands back inside the lookout.
            if ground==Lighthouse.top && Lighthouse.near(pos) && jumpHeight<=Lighthouse.railHeight && verticalSpeed<=0 {
                let inset=P(repeating:Lighthouse.deckLimit)
                pos=Lighthouse.center+clamp(pos-Lighthouse.center,min: -inset,max:inset)
            }
            // A player dropping from a building can land on a stopped car.
            if ground==0,verticalSpeed<=0,let vehicle=world.traffic.first(where:{jumpHeight<=$0.height && $0.overlaps(pos)}) {
                jumpHeight=vehicle.height
                verticalSpeed=0;parachute=false
            }
            // Land on the cap from either a rooftop jump or a high descent.
            if verticalSpeed<=0,let office=world.house(pos),office.overLift(pos),
               (ground==office.roof || (ground==0 && parachute)),
               previousFeet>=office.liftRoof,ground+jumpHeight<=office.liftRoof {
                ground=office.liftRoof
                jumpHeight=0
            } else if parachute {
                if ground==0,verticalSpeed<=0,let roof=world.house(pos,margin:0.45),roof.roofAccessible,jumpHeight<=roof.roof+0.72 {
                    // Land inside the parapet so the wall cannot pin us against the stairwell.
                    let inset=P(repeating:roof.halfWidth-0.8)
                    pos=roof.center+clamp(pos-roof.center,min: -inset,max:inset)
                    ground=roof.surface(pos,below:roof.roof)
                    jumpHeight=0
                }
            } else if let home=world.house(pos,margin:0.45),ground<home.roof {
                let limit:Float=home.contains(pos,margin:-0.8) ? 1.38:0.88
                if jumpHeight>limit {jumpHeight=limit;verticalSpeed=min(0,verticalSpeed)}
            }
            // Round off sub-millimetre drift from repeated descent steps.
            if launchCount>0 && jumpHeight<0.0003 {jumpHeight=0}
            if jumpHeight==0 {
                verticalSpeed=0;parachute=false;pierJump=false;flightRemaining=0
                if swimming {
                    landingTime=0
                    waterMotion=WaterMotion(exitDirection:nil,entryHeight:world.beachHeight(origin))
                } else {landingTime=0.18}
            }
        }
    }
    // Finish crossing the parapet even if the player leaves during the climb.
    func advanceClimb(_ zombie:inout Zombie,_ travel:Float,toward target:Teammate?=nil)->Bool {
        let pos=target?.pos ?? self.pos,ground=target?.ground ?? self.ground
        let riding=target?.riding ?? (ride != nil)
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
            let remaining=dot(zombie.pos-building.center,normal)-(building.halfWidth-1)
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
        if let b=world.house(zombie.pos),b.office,zombie.height>=b.roof,zombie.height<b.liftRoof,
           zombie.height>b.roof || (ground==b.liftRoof && b.contains(pos) && !b.inLift(b.local(zombie.pos))) {
            // Approach the nearest face, then climb vertically before crossing the lip.
            let d=b.local(zombie.pos)
            let edge=b.point(clamp(d,min:b.liftMin,max:b.liftMax))
            let distance=length(edge-zombie.pos)
            if distance>0.02 && zombie.height==b.roof {
                zombie.pos+=(edge-zombie.pos)*(min(distance,travel)/distance)
            } else {
                zombie.height=min(b.liftRoof,zombie.height+travel)
                if zombie.height==b.liftRoof {
                    zombie.pos+=normalize(b.point(P(4,0))-zombie.pos)*0.15
                }
            }
            return true
        }
        guard world.bridgeTarget(from:zombie.pos,to:pos,fromHeight:zombie.height,toHeight:ground)==nil,ground>=Building.rise,!riding,zombie.height==0,zombie.recoil==0,
              let building=world.house(pos),building.roofAccessible,!building.contains(zombie.pos) else{return false}
        let d=zombie.pos-building.center
        let side=abs(d.x)>abs(d.y)
        let normal=side ? P(d.x<0 ? -1:1,0):P(0,d.y<0 ? -1:1)
        // Keep the landing clear of the stairwell and the front door.
        let corner:Float=building.office ? 5:4
        let offset=side ? P(0,d.y<0 ? -corner:corner):P(d.x<0 ? -corner:corner,0)
        let target=building.center+normal*(building.halfWidth+0.5)+offset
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

    func pursuit(_ zombie:Zombie,pushing:Bool=false,toward targetPlayer:Teammate?=nil)->P {
        let player=targetPlayer ?? Teammate(self)
        let pos=player.surfaceGoal,ground=player.ground
        if let target=Lighthouse.chase(zombie,to:pos,height:ground) {return target}
        let goal=world.house(pos) ?? world.balcony(pos,level:ground)
        let current=world.house(zombie.pos) ?? world.balcony(zombie.pos,level:zombie.height)
        if let church=current ?? goal,church.use == .church,!world.inRiver(zombie.pos) {
            let a=zombie.pos-church.center,b=pos-church.center
            let pews=world.furniture[church.items(at:0)]
            func clear(_ from:P,_ to:P)->Bool {
                for (wall,size) in Church.walls {
                    if Furnishing.intersects(from-wall,to-wall,size/2+P(repeating:0.46)) {return false}
                }
                let u=church.local(church.center+from),v=church.local(church.center+to)
                return !pews.contains{$0.blocks(u,v)}
            }
            if clear(a,b) {return pos}
            return church.center+visibleWaypoint([a,b]+Church.waypoints,clear:clear)
        }
        guard let b=current else {
            if let entrance=Stadium.entrance(from:zombie.pos,to:pos) {return entrance}
            if let crossing=world.bridgeTarget(from:zombie.pos,to:pos,fromHeight:zombie.height,toHeight:ground) {return crossing}
            if let b=goal {
                let local=b.local(zombie.pos)
                if b.use == .warehouse {
                    let end:Float=local.y<0 ? -1:1
                    if abs(local.y)<b.halfDepth && abs(local.x)>5 {
                        return b.point(P(local.x<0 ? -7:7,end*(b.halfDepth+1.4)))
                    }
                    return b.point(P(0,end*(b.halfDepth+(abs(local.x)>0.65 ? 1.4:-1.7))))
                }
                let edge=b.halfWidth+1
                if local.y<edge && abs(local.x)>b.halfWidth-1 {
                    return b.point(P(local.x<0 ? -edge:edge,edge+0.4))
                }
                if local.y < -b.halfDepth {return b.point(P(edge,-edge))}
                if abs(local.x)>0.65 {return b.point(P(0,edge))}
                return b.point(P(0,b.halfDepth-1.7))
            }
            return pos
        }
        let here=b.local(zombie.pos)
        func approach(_ destination:P)->P {
            if b.use == .mansion {return world.route(b,here,destination,zombie.height)}
            let goal=b.acrossLanding(here,destination)
            return pushing ? b.point(goal):world.route(b,here,goal,zombie.height)
        }
        let inside=goal?.center==b.center
        let exitEnd:Float=b.use == .warehouse && here.y<0 ? -1:1
        let target=inside ? b.local(pos):P(0,exitEnd*(b.halfDepth-1.7))
        if b.office {
            if zombie.height==b.liftRoof {return inside && ground==b.liftRoof ? pos:b.center}
            let riding=b.inLift(here),goalRiding=inside && ground<=b.roof && b.inLift(target)
            let destination=inside ? min(ground,b.roof):0
            if riding {
                let lane=OfficeLift.lane(here.y)
                let lift=OfficeLift(b,time,lane)
                if goalRiding && lane==OfficeLift.lane(target.y) {return pos}
                if !lift.open(at:destination) {return b.point(P(4.6,lane))}
                return b.point(P(1.6,lane))
            }
            if goalRiding || abs(destination-zombie.height)>0.01 {
                let lane=goalRiding ? OfficeLift.lane(target.y):OfficeLift.nextLane(b,time,zombie.height)
                if here.x>2.2 && abs(here.y-lane)>0.4 {return b.point(P(1.6,here.y))}
                if abs(here.y-lane)>0.25 || !OfficeLift(b,time,lane).open(at:zombie.height) {
                    return approach(P(1.6,lane))
                }
                return b.point(P(4.6,lane))
            }
        }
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
        if stair(p) && !(use == .mansion && height==0 && p.y < -0.5) {
            let flight=max(0,Int(ceil(height/storeyHeight))-1)
            return 2*flight+1
        }
        return 2*Int(round(height/storeyHeight))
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
    enum Kind {case table,chair,sofa,bookcase,bed,desk,swivelChair,files,printer,cargo,counter,pew,kitchen}
    static let churchLayout:[(Kind,P)]=[
        (.pew,P(-2.85,2)),(.pew,P(2.85,2)),(.pew,P(-2.85,4.5)),
        (.pew,P(2.85,4.5)),(.pew,P(-2.85,7)),(.pew,P(2.85,7))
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
        case .kitchen:return P(3.2,0.65)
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
        Self.intersects(a-offset,b-offset,half+P(repeating:0.42))
    }
    static func intersects(_ start:P,_ end:P,_ extent:P)->Bool {
        var lo:Float=0,hi:Float=1
        let v=end-start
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
            let p=room.point(offset+P(x,kind == .kitchen ? -z:z))
            let swap=room.front.x != 0
            boxes.append(Box(p,base+y,swap ? depth:width,height,swap ? width:depth,color,radius:0.035))
        }
        let graphite=0x273549,steel=0x889daf,paper=0xf7f6e8
        switch kind {
        case .kitchen:
            // Painted cabinets, marble worktop, range, sink and refrigerator.
            let sage=0x42786c,brass=0xe6b756
            part(-0.7,0.56,0,5,1.12,d,sage)
            part(-0.7,1.15,0,5.06,0.12,d,paper)
            for x:Float in [-2.55,-1.35,1.15] {
                part(x,0.58,0.66,1.12,0.94,0.05,0x619587)
                part(x,0.94,0.71,0.4,0.06,0.06,brass)
                part(x,2.63,-0.36,1.16,1.06,0.55,sage)
                part(x,2.25,-0.05,0.35,0.06,0.08,brass)
            }
            part(-2,1.22,0,1.35,0.04,0.82,steel)
            part(-2,1.25,0,1.17,0.03,0.66,graphite)
            part(-2,1.5,-0.48,0.08,0.6,0.08,brass)
            part(-2,1.8,-0.25,0.08,0.08,0.53,brass)
            part(-0.1,0.59,0.66,1.25,1.12,0.08,steel)
            part(-0.1,0.53,0.71,1.05,0.66,0.06,graphite)
            part(-0.1,0.97,0.77,1,0.07,0.08,paper)
            for x:Float in [-0.41,0.21] {
                for z:Float in [-0.29,0.29] {part(x,1.24,z,0.44,0.06,0.44,graphite)}
            }
            part(-0.1,2.32,-0.21,1.35,0.18,0.85,steel)
            part(-0.1,2.8,-0.39,0.7,0.86,0.46,graphite)
            part(2.5,1.42,0,1.39,2.84,d,paper)
            part(2.5,1.97,0.66,1.36,0.05,0.04,steel)
            part(2,1.48,0.71,0.08,0.7,0.09,graphite)
            return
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
            if item.kind == .pew || item.kind == .kitchen {return false}
            var candidate=item
            let push=edge/gap*min(length(motion),0.45-gap)
            func fits(_ moved:Furnishing)->Bool {
                let c=moved.offset,r=moved.half
                if room.use == .mansion {
                    guard abs(c.x)+r.x<13.6 && abs(c.y)+r.y<7.6 && abs(c.x)-r.x>6.2 && abs(c.y)-r.y>0.2 else{return false}
                } else if !(abs(c.y)+r.y<room.halfDepth-0.4 && c.x-r.x > 0.4-room.halfWidth && c.x+r.x<(room.use == .warehouse ? 5.6:2.2)) {return false}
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
        func clear(_ a:P,_ b:P)->Bool {
            if room.use == .mansion {
                if height==room.storeyHeight {
                    for x:Float in [-7.825,7.825] {
                        let wall=P(x,-8)
                        if Furnishing.intersects(a-wall,b-wall,P(6.635,0.76)) {return false}
                    }
                }
                if Mansion.blocked(a,b,0.46) || Furnishing.intersects(a-P(4,0),b-P(4,0),P(1.61,3)) {return false}
            }
            return !pieces.contains{$0.blocks(a,b)}}
        if clear(start,goal) {return room.point(goal)}
        var nodes=[start,goal]
        if room.use == .mansion {nodes += Mansion.nodes}
        for piece in pieces {
            for sign in [P(1,1),P(-1,1),P(1,-1),P(-1,-1)] {
                let q=piece.offset+sign*(piece.half+P(repeating:0.53))
                if abs(q.x)<room.halfWidth-0.8 && abs(q.y)<room.halfDepth-0.8 && clear(q,q) {nodes.append(q)}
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


// Derive the platform and every landing gate from the same paused game clock.
struct OfficeLift {
    static let dwell:Float=3,travel:Float=2
    static let stopTime=dwell+travel
    static let slideTime:Float=0.5,doorHalfWidth:Float=1.06
    let opening:Float
    static let entry:Float=2.4*Building.officeScale,halfDepth:Float=1.5*Building.officeScale
    // The avatar must clear both tracks, including the fixed outer jamb.
    static let radius:Float=0.45
    static let lobbyLimit=entry-0.16-0.09/2-radius
    static let carLimit=entry+0.09+0.085/2+radius
    static let backLimit=(5.48-0.09/2)*Building.officeScale-radius
    static let sideClearance=0.12*Building.officeScale+radius
    static let header:Float=2.92,shaftHeight:Float=4.1,capThickness:Float=0.16
    static let lanes=[halfDepth,-halfDepth]
    static func lane(_ z:Float)->Float {z>=0 ? halfDepth:-halfDepth}
    // Pick the next arriving platform while waiting, keeping a rider in their lane.
    static func nextLane(_ b:Building,_ time:Float,_ floor:Float)->Float {
        let leg=Int(time/stopTime)
        for ahead in 0...b.floors {
            let start=Float(leg+ahead)*stopTime
            let arrival=max(time,start+slideTime)
            for lane in lanes where OfficeLift(b,arrival,lane).open(at:floor) {return lane}
        }
        return halfDepth
    }
    let height:Float,stopped:Bool,up:Bool
    init(_ building:Building,_ time:Float,_ lane:Float){
        let count=building.floors
        let cycle=time.truncatingRemainder(dividingBy:Float(2*count)*Self.stopTime)
        let leg=Int(cycle/Self.stopTime)
        let phase=cycle-Float(leg)*Self.stopTime
        up=(leg<count) == (lane>0)
        stopped=phase<Self.dwell
        opening=smoothProgress(min(phase,Self.dwell-phase)/Self.slideTime)
        let step=min(leg,2*count-leg)
        let level=Float(lane>0 ? step:count-step)
        let progress=smoothProgress((phase-Self.dwell)/Self.travel)
        height=(level+(up ? progress:-progress))*Building.rise
    }
    func gap(at floor:Float)->Float {
        stopped && abs(height-floor)<0.01 ? Self.doorHalfWidth*opening:0
    }
    func open(at floor:Float,offset:Float=0)->Bool {
        gap(at:floor)>abs(offset)+Self.radius
    }
}

extension Building {
    func inLift(_ d:P)->Bool {office && d.x>=OfficeLift.entry && d.x<5.7*scale && abs(d.y)<2*OfficeLift.halfDepth}
    // The lift enclosure rises higher than the railing around the roof.
    var liftRoof:Float {roof+OfficeLift.shaftHeight+OfficeLift.capThickness}
    var liftMin:P {P(OfficeLift.lobbyLimit,-liftMax.y)}
    var liftMax:P {P(5.82*scale,3.17*scale)+P(repeating:OfficeLift.radius)}
    func overlapsLiftHousing(_ p:P,feet:Float)->Bool {feet<liftRoof && overLift(p)}
    func overLift(_ p:P)->Bool {
        guard office else{return false}
        let d=local(p)
        return d.x>liftMin.x && d.x<liftMax.x && abs(d.y)<liftMax.y
    }
    func liftStep(from a:P,to b:P,level:Float,time:Float,jump:Float=0)->Float? {
        let aboard=inLift(a),lane=OfficeLift.lane(b.y)
        let offset=b.y-lane
        let lift=OfficeLift(self,time,lane)
        if aboard {
            // A passenger cannot cross the partition, leave through the back,
            // or change floors independently of the platform.
            guard OfficeLift.lane(a.y)==lane,abs(lift.height-level)<0.01 else{return nil}
        } else {
            if b.x<=OfficeLift.lobbyLimit || abs(b.y)>=2*OfficeLift.halfDepth+OfficeLift.sideClearance {return level}
            // Only a step from the lobby can enter a car, never from behind.
            guard a.x<OfficeLift.entry else{return nil}
        }
        guard abs(offset)<OfficeLift.halfDepth-OfficeLift.sideClearance,
              b.x<=OfficeLift.backLimit else{return nil}
        if !aboard || b.x<OfficeLift.carLimit {
            guard jump+2.32<OfficeLift.header,lift.open(at:level,offset:offset) else{return nil}
        }
        return inLift(b) ? lift.height:level
    }
    // Static scenery covers the shaft walls. The gate and moving floor need
    // the current simulation time for shots and the shoulder camera.
    func liftBlocks(from a:P,height h:Float,to b:P,height k:Float,time:Float)->Bool {
        guard office else{return false}
        let start=local(a),end=local(b),delta=end-start
        if delta.x != 0 {
            let t=(OfficeLift.entry-start.x)/delta.x
            let z=start.y+t*delta.y
            if (0...1).contains(t) && abs(z)<2*OfficeLift.halfDepth {
                let lift=OfficeLift(self,time,OfficeLift.lane(z))
                let y=h+t*(k-h)
                let clear=lift.stopped && y>=lift.height && y<lift.height+OfficeLift.header &&
                    abs(z-OfficeLift.lane(z))<lift.gap(at:lift.height)
                if y>=0 && y<roof+OfficeLift.shaftHeight && !clear {return true}
            }
        }
        if k != h {
            for lane in OfficeLift.lanes {
                let t=(OfficeLift(self,time,lane).height-h)/(k-h)
                let d=start+delta*t
                if (0...1).contains(t) && inLift(d) && OfficeLift.lane(d.y)==lane {return true}
            }
        }
        return false
    }
    func drawLift(at time:Float,into boxes:inout [Box]){
        for lane in OfficeLift.lanes {drawCar(OfficeLift(self,time,lane),lane,into:&boxes)}
    }
    private func drawCar(_ lift:OfficeLift,_ lane:Float,into boxes:inout [Box]){
        func part(_ x:Float,_ y:Float,_ z:Float,_ w:Float,_ h:Float,_ d:Float,_ paint:Int,_ glow:Float=0){
            let k=OfficeLift.halfDepth/2
            boxes.append(Box(point(P(x*scale,lane+z*k)),y,w*scale,h,d*k,paint,atan2(across.y,across.x),material:glow))
        }
        let steel=0x324560,yellow=0xffc442
        // Keep the moving deck behind the sill and both sliding tracks.
        part(4.05,lift.height-0.13,0,2.94,0.26,3.66,steel)
        part(4.05,lift.height+0.02,0,2.90,0.04,3.60,0x7393ad)
        part(2.72,lift.height+0.054,0,0.18,0.028,3.5,yellow)
        part(5.48,lift.height+1.05,0,0.09,0.13,3.68,yellow)
        for side:Float in [-1,1] {
            part(5.48,lift.height+0.52,side*1.72,0.09,1.04,0.09,steel)
        }
        for floor in 0...floors {
            let y=Float(floor)*Self.rise
            let open=lift.open(at:y)
            // Two leaves on each side slide on separate tracks into a fixed jamb.
            // Use world widths so the rendered centre gap matches collision exactly.
            let gap=lift.gap(at:y),leaf=OfficeLift.doorHalfWidth/2
            for sign:Float in [-1,1] {
                func panel(_ x:Float,_ z:Float,_ width:Float,_ depth:Float,_ color:Int){
                    let p=point(P(OfficeLift.entry+x,lane+sign*z))
                    boxes.append(Box(p,y+1.48,depth,2.86,width,color,atan2(across.y,across.x)))
                }
                panel(-0.16,leaf*2.5+0.03,leaf+0.06,0.09,steel)
                panel(0.09,leaf*1.5+gap/2-0.01,leaf+0.06,0.085,0x829bb0)
                // Inset the trim into the leaf so their leading faces never coincide.
                let trim:Float=0.07
                panel(-0.02,gap+(leaf+trim)/2,leaf-trim,0.095,0xb3c8d8)
                panel(-0.02,gap+trim/2,trim,0.115,0x34495e)
            }
            part(2.28,y+3.14,0,0.08,0.18,2.9,open ? 0x32f398:0xff7531,4)
            for i in -2...2 {
                let h=Float(2-abs(i))*0.13*(lift.up ? 1:-1)
                part(2.27,y+3.64+h,Float(i)*0.16,0.08,0.16,0.17,0xfff7db,4)
            }
        }
    }
}

extension Game {
    // Carry stationary passengers too. A closing gate settles anyone straddling
    // the threshold on the side occupied by their centre.
    func carryLiftPassengers(){
        func carry(_ p:P,_ level:Float)->(P,Float){
            guard level>=0,let b=world.house(p),b.office,level<=b.roof else{return (p,level)}
            var d=b.local(p)
            guard abs(d.y)<2*OfficeLift.halfDepth else{return (p,level)}
            let lift=OfficeLift(b,time,OfficeLift.lane(d.y))
            let clear=lift.open(at:level,offset:d.y-OfficeLift.lane(d.y))
            if b.inLift(d) {
                if !clear {d.x=max(d.x,OfficeLift.carLimit+0.01)}
                return (b.point(d),lift.height)
            }
            if !clear && d.x>OfficeLift.lobbyLimit && d.x<OfficeLift.entry {
                d.x=OfficeLift.lobbyLimit-0.01
                return (b.point(d),level)
            }
            return (p,level)
        }
        if ride==nil && !underground && !parachute && jumpHeight<OfficeLift.shaftHeight {
            (pos,ground)=carry(pos,ground)
        }
        for i in foes.indices where foes[i].climb==nil && !foes[i].underground {
            let next=carry(foes[i].pos,foes[i].height)
            foes[i].pos=next.0
            foes[i].height=next.1
        }
    }
}


// World offsets from the church centre. The nave runs west to east, and the
// transept crosses it two units west of centre. Positive map Y is south.
enum Church {
    static let crossing=P(-2,0)
    static let east=P(10,0),south=crossing+P(0,9)
    static let walls:[(P,P)] = {
        var runs:[(P,P)]=[(P(-9.85,0),P(0.3,10)),(P(-2,-8.85),P(8,0.3))]
        for side:Float in [-1,1] {
            runs.append((P(9.85,side*3.325),P(0.3,3.35)))
            runs.append((P(-2+side*2.825,8.85),P(2.35,0.3)))
            runs.append((P(-7.925,side*4.85),P(4.15,0.3)))
            runs.append((P(5.925,side*4.85),P(8.15,0.3)))
            for x:Float in [-5.85,1.85] {runs.append((P(x,side*7),P(0.3,4)))}
        }
        return runs
    }()
    static func contains(_ d:P,_ margin:Float)->Bool {
        (abs(d.x)<10+margin && abs(d.y)<5+margin) ||
        (abs(d.x+2)<4+margin && abs(d.y)<9+margin)
    }
    static func solid(_ d:P,_ pad:Float,_ height:Float)->Bool {
        if height>=Building.rise+0.72 {return false}
        if height>=1.1 && ((abs(d.x-9.85)<0.15+pad && abs(d.y)<1.65) ||
            (abs(d.y-8.85)<0.15+pad && abs(d.x+2)<1.65)) {return true}
        return walls.contains { p,size in
            abs(d.x-p.x)<size.x/2+pad && abs(d.y-p.y)<size.y/2+pad
        }
    }
    // Include the outside corners so pursuers can go around either wing.
    static let waypoints:[P]=[
        P(11,0),P(8.8,0),P(-2,10),P(-2,7.8),P(-2,0),P(1,0),P(-7,0),
        P(-11,-6),P(-11,6),P(11,-6),P(11,6),
        P(-7,-10),P(-7,10),P(3,-10),P(3,10)
    ]
}

extension Island {
    mutating func buildChurch(_ church:Building,stone:Int){
        let slate=0x365168,cream=0xffeed1,dark=0x243b59,gold=0xffcd51
        func part(_ p:P,_ y:Float,_ w:Float,_ h:Float,_ d:Float,_ color:Int,_ glow:Float=0){
            blocks.append(Box(church.center+p,y,w,h,d,color,material:glow))
        }
        for (point,size) in Church.walls {part(point,2.25,size.x,4.5,size.y,stone)}
        part(P(9.85,0),4.1,0.3,0.8,3.3,stone)
        part(P(-2,8.85),4.1,3.3,0.8,0.3,stone)
        part(.zero,0.01,19.6,0.02,9.6,0xe7c596)
        part(.zero,4.4,19.6,0.2,9.6,cream)
        part(.zero,0.036,19.4,0.032,2.5,0x963747)
        part(Church.crossing,0.068,2.5,0.028,17.5,0x963747)
        part(P(-9.6,0),2.55,0.18,2.6,0.31,0xe6b454)
        part(P(-9.6,0),3,0.18,0.31,1.6,0xe6b454)
        for bay in church.lightingCenters {
            part(bay-church.center+church.vector(Building.lightOffset),Building.rise-Building.lightInset,2.6,0.08,0.68,0xfff5ba,7)
        }
        for side:Float in [-1,1] {
            part(P(-2,side*6.8),0.01,7.6,0.02,4,0xe7c596)
            part(P(-2,side*6.8),4.4,7.6,0.2,4,cream)
            part(P(10.03,side*1.77),1.82,0.36,3.64,0.24,cream)
            part(P(-2+side*1.77,9.03),1.82,0.24,3.64,0.36,cream)
            for x:Float in [-8,3.6,6,8.4] {
                part(P(x,side*4.85),2.35,1.82,2.66,0.43,dark)
                for j in -1...1 {
                    let paint=[0x3482cc,0xf7c553,0xc94462][j+1]
                    part(P(x+Float(j)*0.53,side*4.85),2.35,0.46,2.36,0.49,paint)
                }
                part(P(x,side*4.85),2.54,1.71,0.11,0.54,dark)
            }
            for x:Float in [-5.85,1.85] {
                part(P(x,side*6.93),2.35,0.44,2.66,1.96,dark)
                for j in -1...1 {
                    let paint=[0x3482cc,0xf7c553,0xc94462][j+1]
                    part(P(x,side*6.93+Float(j)*0.56),2.35,0.49,2.36,0.48,paint)
                }
            }
            // The lower north-south roof tucks into the taller nave.
            for transverse in [false,true] {
                let run:Float=transverse ? 4.45:5.45
                let rise:Float=transverse ? 2.35:3.15
                let origin=transverse ? Church.crossing:P.zero
                let axis=transverse ? P(1,0):P(0,1)
                let along=transverse ? P(0,1):P(1,0)
                let half:Float=transverse ? 9:10
                let mid=church.center+origin+axis*(side*run/2)
                let yaw:Float=transverse ? -.pi/2:0
                blocks.append(Box(mid,4.5+rise/2,half*2+1,0.29,length(P(run,rise)),slate,yaw,
                                  pitch:side*atan2(rise,run),landscape:.roof))
                for row in 0..<16 {
                    let width=2*(run-0.45)*(1-Float(row)/16)
                    let p=origin+along*(side*(half-0.15))
                    part(p,4.5+rise*(Float(row)+0.5)/16,transverse ? width:0.3,rise/16,transverse ? 0.3:width,stone)
                }
            }
        }
        part(.zero,7.73,21.15,0.29,0.43,dark)
        part(Church.crossing,6.92,0.43,0.27,19.15,dark)
        part(P(-2,9.36),3.84,4.5,0.3,1.4,slate)
        part(P(10.36,0),3.84,1.4,0.3,4.5,slate)
        // The belfry sits above the intersection of the two roof ridges.
        let tower=Church.crossing
        part(tower,6.85,3.7,4.7,3.7,stone)
        part(tower,9.2,4.2,0.36,4.2,cream)
        for x:Float in [-1.58,1.58] {
            for z:Float in [-1.58,1.58] {part(tower+P(x,z),10.49,0.48,2.3,0.48,stone)}
        }
        part(tower,10.83,1.09,1.48,1.09,0xe7a930)
        part(tower,10.07,1.59,0.32,1.59,0xffcf52)
        part(tower,9.79,0.33,0.38,0.33,dark)
        for i in 0..<15 {
            let w=4.5-Float(i)*0.29
            part(tower,11.75+Float(i)*0.3,w,0.32,w,slate)
        }
        part(tower,16.92,0.24,2,0.24,gold)
        part(tower,17.25,1.25,0.23,0.23,gold)
    }
}

// Four suites open onto the two landings of a central stair hall.
enum Mansion {
    static let rise:Float=6
    static let railX:Float=5.4,railZ:Float=12,railHeight:Float=1

    static let reception:[(Furnishing.Kind,P)]=[
        // Sitting room and library
        (.sofa,P(-10,6.6)),(.table,P(-11,4)),(.chair,P(-11,2.45)),
        (.bookcase,P(-9,-7)),(.bookcase,P(-11,-7)),(.sofa,P(-10,-1)),
        // Dining room and kitchen
        (.table,P(11,4)),(.chair,P(11,2.5)),(.chair,P(11,5.5)),
        (.kitchen,P(10,-0.85)),(.table,P(11,-4)),(.chair,P(11,-5.5))
    ]
    static let bedrooms:[(Furnishing.Kind,P)]=[-1,1].flatMap { (side:Float) -> [(Furnishing.Kind,P)] in
        let x=side*11
        return [(.bed,P(x,-6)),(.table,P(side*9,-6)),(.bookcase,P(x,0.65)),
                (.bed,P(x,3)),(.table,P(side*9,2)),(.sofa,P(x,6.6))]
    }
    static let lights=[P(-9,-4),P(-9,4),P(0,-4),P(0,4),P(10,-4),P(10,4)]
    static let nodes:[P]=[P(0,-6.5),P(0,-9.5)]+[-8,-4,1,4,8].flatMap {x -> [P] in [P(x,4),P(x,-4)]}
    static let walls:[(P,P)]={
        var result=[(P,P)]()
        for s:Float in [-1,1] {
            result.append((P(s*10,0),P(8,0.3)))
            result.append((P(s*6,0),P(0.3,5)))
            for z:Float in [-6.75,6.75] {result.append((P(s*6,z),P(0.3,2.5)))}
        }
        return result
    }()
    static func blocked(_ a:P,_ b:P,_ pad:Float)->Bool {
        walls.contains{p,size in Furnishing.intersects(a-p,b-p,size/2+P(repeating:pad))}
    }
}

extension Island {
    mutating func buildMansion(_ house:Building,stone:Int){
        let cream=0xfff2d3,slate=0x35445d,wood=0x814631,gold=0xf3bd58
        func part(_ x:Float,_ y:Float,_ z:Float,_ w:Float,_ h:Float,_ d:Float,_ paint:Int,_ glow:Float=0){
            blocks.append(Box(house.point(P(x,z)),y,d,h,w,paint,material:glow))
        }
        let edge=Mansion.railX,end=Mansion.railZ,deck=house.storeyHeight
        let top=house.roof-0.2,wall=deck-0.2
        part(0,0.01,0,27.6,0.02,15.6,0xb97950)
        // Rear doors open from the landing onto a cantilevered stone balcony.
        // Keep the wall below the threshold. The interior slab stops at -7.8
        // and the exterior deck starts at the outer face of the wall (-8.3).
        part(0,(deck-0.2)/2,-8,28,deck-0.2,0.6,stone)
        // Cut the masonry back to the outside of the wooden lining. Only the
        // lining should expose faces inside the opening, including overhead.
        let opening:Float=1.65,jamb:Float=0.18,lintel:Float=0.2
        let cut=opening+jamb,head=deck+3.2+lintel
        part(0,deck-0.1,-8.05,2*cut,0.2,0.5,cream)
        part(0,(top+head)/2,-8,2*cut,top-head,0.6,stone)
        part(0,deck-0.17,-10.3,2*edge+0.3,0.34,4,cream)
        part(0,deck-0.27,-10.315,2*edge+0.36,0.08,4.03,slate)
        part(0,deck+0.94,-end,2*edge,0.12,0.14,wood)
        part(0,deck+0.14,-end,2*edge,0.08,0.09,slate)
        for i in -15...15 {
            part(Float(i)*edge/16,deck+0.52,-end,0.065,0.8,0.065,slate)
        }
        for side:Float in [-1,1] {
            part(side*(14+cut)/2,deck+(wall-0.2)/2,-8,14-cut,wall+0.2,0.6,stone)
            part(side*(opening+jamb/2),deck+1.6,-8,jamb,3.2,0.78,wood)
            part(side*edge,deck+0.94,-10.10,0.14,0.12,3.68,wood)
            part(side*edge,deck+0.14,-10.10,0.09,0.08,3.68,slate)
            for i in 2...11 where i != 6 {
                part(side*edge,deck+0.52,-8-Float(i)/3,0.065,0.8,0.065,slate)
            }
            for z:Float in [-12,-10,-8.5] {
                part(side*edge,deck+0.48,z,0.18,1,0.18,slate)
                part(side*edge,deck+1.04,z,0.24,0.1,0.24,gold)
            }
        }
        part(0,head-lintel/2,-8,2*cut,lintel,0.78,wood)
        part(0,(top+3.2)/2,8,28,top-3.2,0.6,stone)
        for s:Float in [-1,1] {
            part(s*14,top/2,0,0.6,top,16,stone)
            part(s*7.825,1.6,8,12.35,3.2,0.6,stone)
            for x:Float in [2.35,13.6] {
                part(s*x,top/2,8.52,0.64,top,0.68,cream)
                for y:Float in [0.24,top-0.25] {part(s*x,y,8.52,0.94,0.48,1,cream)}
            }
            if s>0 {part(0,deck-0.04,8.32,28.6,0.24,0.2,cream)}
            else {
                let start=edge+0.15
                for sign:Float in [-1,1] {
                    part(sign*(start+14.3)/2,deck-0.04,-8.32,14.3-start,0.24,0.2,cream)
                }
            }
            part(s*14.32,deck-0.04,0,0.2,0.24,16.6,cream)
        }
        // The intermediate deck surrounds one flight. The ceiling is unbroken.
        part(-5.7,deck-0.1,0,16.2,0.2,15.6,0xc58c5c)
        part(9.8,deck-0.1,0,8,0.2,15.6,0xc58c5c)
        for z:Float in [-5.4,5.4] {part(4.1,deck-0.1,z,3.4,0.2,4.8,0xc58c5c)}
        let steps=Int(deck/0.25),run=6/Float(steps)
        for i in 0..<steps {
            let z=3-(Float(i)+0.5)*run,h=Float(i+1)*0.25
            part(4.1,h-0.07,z,3.4,0.14,run+0.04,wood)
            part(4.1,h,z+run/2-0.02,3.4,0.035,0.05,gold)
        }
        // The stringers and handrails follow the full flight.
        for x:Float in [2.45,5.75] {
            for h:Float in [deck/2-0.11,deck/2+1.1] {
                blocks.append(Box(house.point(P(x,0)),h,0.17,h<deck/2 ? 0.25:0.14,length(P(deck,6)),wood,
                                  .pi/2,radius:0.035,pitch:atan2(deck,6)))
            }
            for i in 1..<steps {
                let z=3-Float(i)*run,y=Float(i)*0.25
                part(x,y+0.56,z,0.065,1.1,0.065,cream)
                part(x,y+0.65,z,0.11,0.14,0.11,gold)
            }
            for z:Float in [-3,3] {
                let y:Float=z<0 ? deck:0
                part(x,y+0.61,z,0.24,1.22,0.24,wood)
                part(x,y+1.26,z,0.31,0.13,0.31,gold)
            }
        }
        // Guard the two exposed edges of the upstairs opening.
        part(2.45,deck+1.1,0,0.16,0.14,6,wood)
        part(4.1,deck+1.1,3,3.46,0.14,0.16,wood)
        for i in 0..<18 {part(2.45,deck+0.54,3-Float(i)/3,0.075,1.08,0.075,cream)}
        for i in 1...10 {part(2.45+Float(i)*0.33,deck+0.54,3,0.075,1.08,0.075,cream)}
        // Gilt-framed island landscapes on both faces of each room divider.
        func painting(_ x:Float,_ y:Float,_ side:Float,_ dusk:Bool){
            func layer(_ dx:Float,_ dy:Float,_ depth:Float,_ w:Float,_ h:Float,_ color:Int){
                part(x+dx,y+dy,side*(0.16+depth),w,h,0.035,color)
            }
            layer(0,0,0,3.25,2.12,wood)
            layer(0,0,0.03,3.1,1.98,gold)
            layer(0,0,0.06,2.94,1.83,cream)
            layer(0,0,0.09,2.67,1.58,dusk ? 0xd67374:0x78ccdc)
            layer(0.73,0.38,0.12,0.43,0.43,0xffdf87)
            layer(0,-0.46,0.12,2.67,0.66,dusk ? 0x55497b:0x217f9c)
            for i in 0..<6 {
                let h=Float(6-i)*0.105
                layer(-1.2+Float(i)*0.28,-0.16+h/2,0.15,0.28,h,dusk ? 0x433755:0x285e63)
            }
            layer(0.73,-0.32,0.15,0.54,0.06,0xffce83)
            layer(0.64,-0.51,0.15,0.31,0.05,0xffce83)
        }
        for y:Float in [0,deck] {
            for side:Float in [-1,1] {
                painting(-10,y+2.55,side,(side>0) == (y==0))
                if y>0 || side>0 {painting(y==0 ? 10:8.35,y+2.55,side,(side<0) == (y==0))}
            }
            for (p,size) in Mansion.walls {part(p.x,y+wall/2,p.y,size.x,wall,size.y,cream)}
            for p in Mansion.lights {
                part(p.x-1,y+deck-Building.lightInset,p.y,2.6,0.08,0.68,0xfff5ba,7)
                part(p.x,y+0.04,p.y,5,0.04,4.6,gold)
                part(p.x,y+0.065,p.y,4.7,0.02,4.3,y==0 ? 0xa33749:0x187777)
            }
            for s:Float in [-1,1] {
                for z:Float in [-4,4] {
                    part(s*6,y+(wall+3.2)/2,z,0.3,wall-3.2,3,cream)
                    part(s*14,y+2.25,z,0.66,2.5,3,slate)
                    part(s*14,y+2.25,z,0.7,2.2,2.7,0x5ba6bf,5)
                }
                // Leave the entire sill clear of the partitions at ±6 and
                // the front portico columns. Rear windows flank the balcony.
                let inner:Float=s>0 ? 4.1:3.8
                for x:Float in [-11.8,-8.2,-inner,inner,8.2,11.8] {
                    part(x,y+2.25,s*8,2.36,2.66,0.66,slate)
                    part(x,y+2.25,s*8,2.08,2.38,0.7,0x5ba6bf,5)
                    part(x,y+2.25,s*8,0.1,2.4,0.74,cream)
                    part(x,y+2.65,s*8,2.1,0.1,0.76,cream)
                    part(x,y+0.92,s*8,2.66,0.16,1,cream)
                }
            }
        }
        part(0,deck+2.2,8,2.6,2.8,0.7,slate)
        part(0,deck+2.2,8,2.3,2.5,0.74,0x5ba6bf,5)
        part(0,house.roof-0.1,0,29.4,0.3,18.2,cream)
        for i in 0..<7 {
            let t=Float(i)
            part(0,house.roof+0.25+t*0.4,0,29-t*2,0.42,17.8-t*2,slate)
            part(0,house.roof+0.25+t*0.4,8,7-t,0.42,2.6,cream)
        }
        for x:Float in [-10,10] {
            part(x,house.roof+2,-2,1.4,3.6,1.4,wood)
            part(x,house.roof+3.8,-2,1.7,0.3,1.7,cream)
        }
        // Gravel walks around the house and paired rose beds along the approach.
        part(0,0.034,15.5,3.6,0.06,17,0xe7c995)
        for s:Float in [-1,1] {
            part(0,0.03,s*10,34,0.05,2,0xe7c995)
            part(s*16,0.03,0,2,0.05,18,0xe7c995)
            for x:Float in [4,12] {
                part(s*x,0.21,16,2.2,0.42,8,0x247446)
                part(s*x,0.45,16,1.7,0.18,7.6,0x45a552)
                for i in 0..<10 {
                    let dx:Float=i%2==0 ? -0.4:0.4
                    part(s*x+dx,0.61,12.6+Float(i)*0.75,0.54,0.24,0.52,i%3==0 ? cream:0xf55073)
                }
            }
            for z:Float in [-12,12,19] {
                part(s*18,0.65,z,0.34,1.3,0.34,wood)
                part(s*18,1.9,z,2,1.9,2,0x217348)
                part(s*18,3.1,z,1.3,1.2,1.3,0x399854)
            }
        }
    }
}
