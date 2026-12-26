import simd

struct Building {
    let center:P, floors:Int, front:P
    let furnitureStart:Int
    func items(at height:Float)->Range<Int> {
        let floor=Int(round(height/Self.rise))
        guard floor>=0 && floor<floors && abs(height-Float(floor)*Self.rise)<0.1 else{return 0..<0}
        let first=furnitureStart+floor*Furnishing.layout.count
        return first..<(first+Furnishing.layout.count)
    }
    // Cardinal axes keep the stair and doorway collision planes exact.
    var across:P {P(front.y,-front.x)}
    func vector(_ d:P)->P {across*d.x+front*d.y}
    func point(_ d:P)->P {center+vector(d)}
    func local(_ p:P)->P {let d=p-center;return P(dot(d,across),dot(d,front))}
    static let rise:Float=4.5
    var roof:Float {Float(floors)*Self.rise}
    func contains(_ p:P,margin:Float=0)->Bool {
        let d=local(p)
        return max(abs(d.x),abs(d.y))<6+margin
    }
    func stair(_ local:P)->Bool {local.x>=2.4 && local.x<=5.8 && abs(local.y)<3}
    func solid(_ p:P,_ pad:Float,_ height:Float)->Bool {
        let d=local(p)
        if height>=roof+0.72 {return false}
        if max(abs(d.x),abs(d.y))<5.7-pad {return false}
        let door=height<1.1 && d.y>4 && abs(d.x)<1.65-pad
        return !door
    }
    // Run a continuous slope through the centres of the visible treads.
    // Movement, camera height and shot calculations all use this surface.
    func surface(_ p:P,below height:Float)->Float {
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
    mutating func building(_ p:P,_ n:Int,_ c:Int,front:P){
        let house=Building(center:p,floors:n,front:front,furnitureStart:furniture.count)
        buildings.append(house)
        for level in 0..<n {
            for (kind,offset) in Furnishing.layout {
                furniture.append(Furnishing(room:house,offset:offset,kind:kind,base:Float(level)*Building.rise,back:offset.y>0 ? 1:-1))
            }
        }
        let trimColor=c==0xffda96 ? 0x157a72:c==0x8ae3cb ? 0xb53e54:c==0xff9981 ? 0x3755a2:0x9b4429
        let dark=0x243b59, ivory=0xffeed1, accent=n==1 ? trimColor:0x1579ae
        func block(_ x:Float,_ y:Float,_ z:Float,_ w:Float,_ h:Float,_ d:Float,_ color:Int,_ material:Float=0)->Box {
            Box(house.point(P(x,z)),y,front.x==0 ? w:d,h,front.x==0 ? d:w,color,material:material,landscape:color==0x687692 ? .roof:.fixed)
        }
        blocks.append(block(0,0.008,0,11.6,0.016,11.6,0xe7c596))
        for floor in 0..<n {
            let y=Float(floor)*Building.rise
            let top=y+Building.rise
            let deck=floor==n-1 ? 0x687692:0xe7c596
            // A continuous floor except for the stairwell.
            blocks.append(block(-1.8,top-0.1,0,8.4,0.2,12,deck))
            for sign:Float in [-1,1] {
                blocks.append(block(4.2,top-0.1,sign*4.5,3.6,0.2,3,deck))
                blocks.append(block(sign*5.85,y+2.15,0,0.3,4.3,12,c))
                blocks.append(block(sign*3.75,y+2.15,5.85,4.2,4.3,0.3,c))
                blocks.append(block(0,top-0.25,sign*6,12.1,0.25,0.12,ivory))
                blocks.append(block(sign*6,top-0.25,0,0.12,0.25,12.1,ivory))
                for pane:Float in [-3.6,3.6] {
                    blocks.append(block(pane,y+2.2,sign*5.86,2.6,2.24,0.38,dark))
                    blocks.append(block(pane,y+2.2,sign*5.86,2.31,1.94,0.42,0x3fa3cd,5))
                    blocks.append(block(sign*5.86,y+2.2,pane,0.39,2.24,2.6,dark))
                    blocks.append(block(sign*5.86,y+2.2,pane,0.43,1.94,2.31,0x3fa3cd,5))
                }
            }
            blocks.append(block(0,y+2.15,-5.85,11.4,4.3,0.3,c))
            if floor==0 {
                blocks.append(block(0,top-0.5,5.85,3.3,0.6,0.3,c))
            } else {
                blocks.append(block(0,y+2.15,5.85,3.3,4.3,0.3,c))
            }
            for i in 0..<18 {
                let z=3-(Float(i)+0.5)/3
                let tread=y+(Float(i)+0.5)*0.25
                blocks.append(block(4.05,tread-0.125,z,3.3,0.25,1/3,0x995433))
                blocks.append(block(4.05,tread-0.022,z+0.143,3.3,0.048,0.05,0xffca51,4))
            }
            blocks.append(block(-1,top-0.24,0,2.6,0.08,0.68,0xfff5ba,4))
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
            for j in -2...2 {
                blocks.append(block(1.6-abs(Float(j))*0.25,y+0.035,4+Float(j)*0.27,0.3,0.03,0.28,0x008964))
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
            // The flue sits on the rear parapet, clear of the playable roof.
            blocks.append(block(-3.75,5.13,-5.88,0.95,1.72,0.57,0xa84b34))
            for y:Float in [4.94,5.39,5.84] {
                blocks.append(block(-3.75,y,-5.88,0.98,0.065,0.61,0xe5b783))
            }
            blocks.append(block(-3.75,6,-5.88,1.17,0.22,0.82,dark))
        }
        blocks.append(block(0,0.024,6.48,2.75,0.048,0.92,accent))
        for i in -4...4 {
            blocks.append(block(Float(i)*0.5,3.68,6.37,0.5,0.22,1.24,i%2==0 ? accent:ivory))
        }
        for side:Float in [-1,1] {
            blocks.append(block(0,house.roof+0.3,side*5.88,12,0.6,0.24,accent))
            blocks.append(block(side*5.88,house.roof+0.3,0,0.24,0.6,12,accent))
        }
    }
}
extension Game {
    var feet:Float {ground+jumpHeight}
    func jump(){
        guard mode == .play, ride==nil, jumpHeight==0, verticalSpeed==0 else{return}
        verticalSpeed=Tuning.Player.jumpSpeed
    }
    func walk(_ origin:P,_ displacement:P,_ base:Float,_ lift:Float=0,avoidingFurniture:Bool=false)->(P,Float) {
        var p=origin, floorY=base
        let steps=max(1,Int(ceil(length(displacement)/0.22)))
        let delta=displacement/Float(steps)
        for _ in 0..<steps {
            for v in [P(delta.x,0),P(0,delta.y)] where v != .zero {
                let next=p+v
                if world.blocked(next,0.45,floorY+lift) {
                    // An avatar landing on a parapet must be able to step back inside.
                    guard let home=world.house(p,margin:0.46), floorY==home.roof,
                          home.solid(p,0.45,home.roof),
                          length(next-home.center)<length(p-home.center) else {continue}
                }
                if let house=world.house(next) {
                    if avoidingFurniture && world.furnitureBlocks(house,p,next,floorY) {continue}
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
        if let line=ride {advanceRide(line,dt);return}
        let previous=ground
        (pos,ground)=walk(pos,displacement,ground,jumpHeight)
        if previous-ground>0.4 && world.house(pos)==nil {jumpHeight+=previous-ground}
        if verticalSpeed != 0 || jumpHeight>0 {
            verticalSpeed-=Tuning.Player.gravity*dt
            if ground==0 && jumpHeight>2 && verticalSpeed<0 {parachute=true}
            if parachute {
                verticalSpeed=max(-3,verticalSpeed)
            }
            jumpHeight=max(0,jumpHeight+verticalSpeed*dt)
            if parachute {
                if let roof=world.house(pos,margin:0.45),jumpHeight<=roof.roof+0.72 {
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
            if jumpHeight==0 {landingTime=0.18;verticalSpeed=0;parachute=false}
        }
    }
    // Finish crossing the parapet even if the player leaves during the climb.
    func advanceClimb(_ zombie:inout Zombie,_ travel:Float)->Bool {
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
              let building=world.house(pos),!building.contains(zombie.pos) else{return false}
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
        let next=walk(zombie.pos,delta*(min(distance,travel)/distance),0).0
        guard next != zombie.pos else{return false}
        zombie.pos=next
        return true
    }

    func pursuit(_ zombie:Zombie)->P {
        let goal=world.house(pos)
        guard let b=world.house(zombie.pos) else {
            if let crossing=world.bridgeTarget(from:zombie.pos,to:pos) {return crossing}
            if let b=goal {
                let local=b.local(zombie.pos)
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
        let inside=goal?.center==b.center
        let target=inside ? b.local(pos):P(0,4.3)
        let level=b.routeLevel(here,zombie.height)
        let destination=inside ? b.routeLevel(target,ground):0
        if level%2==1 {
            // Stay between the rails, even when the last tread is flush with the floor.
            if level==destination {return pos}
            return b.point(P(4,destination>level ? -4:4))
        }
        if level==destination {
            if !inside && abs(here.x)<0.65 && here.y>3.9 {return b.point(P(0,7.4))}
            return world.route(b,here,b.acrossLanding(here,target),zombie.height)
        }
        let side:Float=destination>level ? 1:-1
        if here.y*side>=3 && abs(here.x-4)<0.35 {
            return b.point(P(4,-4*side))
        }
        return world.route(b,here,b.acrossLanding(here,P(4,4*side)),zombie.height)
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
    enum Kind {case table,chair,sofa,bookcase,bed}
    static let layout:[(Kind,P)]=[
        (.table,P(-3,0)),(.chair,P(-3,-1.65)),(.chair,P(-3,1.65)),
        (.sofa,P(-3.75,4.55)),(.bookcase,P(-4.25,-4.95)),(.bed,P(-1.25,-4.1))
    ]
    let kind:Kind,base:Float,back:Float
    var position:P {room.point(offset)}
    var half:P {
        switch kind {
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
    func draw(into boxes:inout [Box]){
        let table=kind == .table
        let w=half.x*2,d=half.y*2
        let h:Float=table ? 1.02:0.56
        let wood=0x88452a, fabric=0x168a91
        func part(_ x:Float,_ y:Float,_ z:Float,_ width:Float,_ height:Float,_ depth:Float,_ color:Int){
            let p=room.point(offset+P(x,z))
            let swap=room.front.x != 0
            boxes.append(Box(p,base+y,swap ? depth:width,height,swap ? width:depth,color,radius:0.035))
        }
        switch kind {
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
    mutating func bumpFurniture(_ player:P,from previous:P,height:Float=0,foes:[Zombie]=[]){
        guard let room=house(player) else{return}
        let p=room.local(player),motion=p-room.local(previous)
        let indices=room.items(at:height)
        for i in indices {
            let item=furniture[i],r=item.half
            let delta=item.offset-p
            let edge=delta-clamp(delta,min: -r,max:r)
            let gap=length(edge)
            guard gap<0.45 && gap>0 && dot(motion,edge)>0 else{continue}
            let push=edge/gap*min(length(motion),0.45-gap)
            for step in [P(push.x,0),P(0,push.y)] where step != .zero {
                var moved=furniture[i]
                moved.offset+=step
                let c=moved.offset
                guard abs(c.y)+r.y<5.6 && c.x-r.x > -5.6 && c.x+r.x<2.2 else{continue}
                if c.y+r.y>4 && abs(c.x)<1.65+r.x {continue}
                if indices.contains(where:{ j in
                    let other=furniture[j],d=c-other.offset,bounds=r+other.half
                    return j != i && abs(d.x)<bounds.x && abs(d.y)<bounds.y
                }) {continue}
                if foes.contains(where:{z in
                    let q=room.local(z.pos)
                    return abs(z.height-height)<1 && moved.blocks(q,q)
                }) {continue}
                furniture[i]=moved
            }
        }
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
                if abs(q.x)<5.2 && abs(q.y)<5.2 && clear(q,q) {nodes.append(q)}
            }
        }
        var costs=Array(repeating:Float.infinity,count:nodes.count)
        var first=Array(repeating:0,count:nodes.count)
        var visited=Set<Int>()
        costs[0]=0
        while let i=nodes.indices.filter({!visited.contains($0)}).min(by:{costs[$0]<costs[$1]}),costs[i].isFinite {
            if i==1 {return room.point(nodes[first[i]])}
            visited.insert(i)
            for j in nodes.indices where !visited.contains(j) {
                let cost=costs[i]+length(nodes[j]-nodes[i])
                if cost<costs[j] && clear(nodes[i],nodes[j]) {
                    costs[j]=cost
                    first[j]=i==0 ? j:first[i]
                }
            }
        }
        return room.point(goal)
    }
}
