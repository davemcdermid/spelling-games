import simd

struct Building {
    let center:P, floors:Int
    static let rise:Float=4.5
    var roof:Float {Float(floors)*Self.rise}
    func contains(_ p:P,margin:Float=0)->Bool {
        let d=p-center
        return max(abs(d.x),abs(d.y))<6+margin
    }
    func stair(_ local:P)->Bool {local.x>=2.4 && local.x<=5.8 && abs(local.y)<3}
    func solid(_ p:P,_ pad:Float,_ height:Float)->Bool {
        let d=p-center
        if height>=roof+0.72 {return false}
        if max(abs(d.x),abs(d.y))<5.7-pad {return false}
        let door=height<1.1 && d.y>4 && abs(d.x)<1.65-pad
        return !door
    }
    // Each flight has 18 quarter-unit steps and a landing at either end.
    func surface(_ p:P,below height:Float)->Float {
        let d=p-center
        if stair(d) {
            let step=min(18,max(1,ceil((3-d.y)*3)))*0.25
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
    mutating func building(_ p:P,_ n:Int,_ c:Int){
        let house=Building(center:p,floors:n)
        buildings.append(house)
        let dark=0x243b59, ivory=0xffeed1, accent=n==1 ? 0xdb4b39:0x1579ae
        func block(_ x:Float,_ y:Float,_ z:Float,_ w:Float,_ h:Float,_ d:Float,_ color:Int,_ material:Float=0)->Box {
            Box(p+P(x,z),y,w,h,d,color,material:material)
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
                    blocks.append(block(pane,y+2.2,sign*5.86,2.31,1.94,0.42,0x3fa3cd,3))
                    blocks.append(block(sign*5.86,y+2.2,pane,0.39,2.24,2.6,dark))
                    blocks.append(block(sign*5.86,y+2.2,pane,0.43,1.94,2.31,0x3fa3cd,3))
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
                let tread=y+Float(i+1)*0.25
                blocks.append(block(4.05,tread-0.125,z,3.3,0.25,1/3,0x995433))
                blocks.append(block(4.05,tread-0.022,z+0.143,3.3,0.048,0.05,0xffca51,4))
            }
            blocks.append(block(-1,top-0.24,0,2.6,0.08,0.68,0xfff5ba,4))
            // Bright arrows on the landing point towards the stairs.
            for j in -2...2 {
                blocks.append(block(1.6-abs(Float(j))*0.25,y+0.035,4+Float(j)*0.27,0.3,0.03,0.28,0x008964))
            }
        }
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
        guard mode == .play, jumpHeight==0, verticalSpeed==0 else{return}
        verticalSpeed=7.7
    }
    func walk(_ origin:P,_ displacement:P,_ base:Float,_ lift:Float=0)->(P,Float) {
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
                    let y=house.surface(next,below:floorY+0.32)
                    if floorY-y>0.34 {continue}
                    // No entry underneath a flight from its high end.
                    let local=next-house.center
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
        let previous=ground
        (pos,ground)=walk(pos,displacement,ground,jumpHeight)
        if previous-ground>0.4 && world.house(pos)==nil {jumpHeight+=previous-ground}
        if verticalSpeed != 0 || jumpHeight>0 {
            verticalSpeed-=18*dt
            jumpHeight=max(0,jumpHeight+verticalSpeed*dt)
            if let home=world.house(pos,margin:0.45),ground<home.roof {
                let limit:Float=home.contains(pos,margin:-0.8) ? 1.38:0.88
                if jumpHeight>limit {jumpHeight=limit;verticalSpeed=min(0,verticalSpeed)}
            }
            if jumpHeight==0 {verticalSpeed=0}
        }
    }
    // Follow the same landing circuit on each floor.
    func pursuit(_ zombie:inout Zombie)->P {
        let goal=world.house(pos)
        let current=world.house(zombie.pos)
        if current==nil {
            zombie.waypoint=0
            if let b=goal {
                let local=zombie.pos-b.center
                if local.y<7 && abs(local.x)>5 {
                    return b.center+P(local.x<0 ? -7:7,7.4)
                }
                if local.y < -6 {return b.center+P(7,-7)}
                if abs(local.x)>0.65 {return b.center+P(0,7)}
                return b.center+P(0,4.3)
            }
            return pos
        }
        guard let b=current else{return pos}
        let targetY=goal?.center==b.center ? ground:0
        let local=zombie.pos-b.center
        if abs(targetY-zombie.height)<0.32 {
            if b.stair(local) && abs(local.y)>2.4 {
                return b.center+P(4,local.y>0 ? 4.2:-4.2)
            }
            if local.x>2.3 && abs(local.y)>3 && (pos.y-b.center.y)*local.y<9 {
                return b.center+P(1,local.y>0 ? 4.2:-4.2)
            }
            zombie.waypoint=0
            if goal?.center==b.center {return pos}
            if abs(local.x)>0.7 || local.y<3.9 {return b.center+P(0,4.3)}
            return b.center+P(0,7.4)
        }
        let up=targetY>zombie.height
        let sign:Float=up ? 1:-1
        let points=[P(1,sign*4.2),P(4,sign*4.2),P(4,-sign*4.2),P(1,-sign*4.2)]
        if b.stair(local) {zombie.waypoint=2}
        else if length(local-points[zombie.waypoint])<0.38 {zombie.waypoint=(zombie.waypoint+1)%4}
        return b.center+points[zombie.waypoint]
    }
}
