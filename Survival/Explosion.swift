import simd

// The game clock stops during spelling and shopping, freezing each burst in place.
struct Explosion {
    static let lifetime:Float=0.78
    let center:P, floor:Float, start:Float
    var blast=false
    init(impact:P,height:Float,at time:Float){
        center=impact;floor=height;start=time;blast=true
    }
    let rotation=Float.random(in:0..<(2 * .pi))
    init(_ zombie:Zombie,at time:Float){
        center=zombie.pos;floor=zombie.height;start=time
    }
    func draw(at time:Float,into boxes:inout [Box]){
        let t=time-start
        guard t>=0 && t<Self.lifetime else{return}
        if blast {
            let f=min(1,t/0.42)
            for i in 0..<36 where f<1 {
                let a=Float(i)*Float.pi/18
                let p=center+P(sin(a),cos(a))*Grenade.radius*f
                let size=0.28*(1-f)
                boxes.append(Box(p,floor+0.12+sin(f*Float.pi)*0.36,size,size,0.5,0xffae2b,a,material:4))
            }
        }
        if t<0.16 {
            let size=1.26*(1-t/0.16)
            boxes.append(Box(center,floor+1.18,size,size,size,0xfff391,rotation+t*8,material:4,pitch:t*6))
        }
        // A ring of golden sparks expands around the impact.
        if t<0.34 {
            let phase=t/0.34
            for i in 0..<16 {
                let a=rotation+Float(i)*Float.pi/8
                let p=center+P(sin(a),cos(a))*(0.35+1.6*phase)
                let w=0.135*(1-phase)
                boxes.append(Box(p,floor+1.1+0.25*phase,w,w,0.32,0xffce39,a,material:4))
            }
        }
        let palette=[0x9bea43,0x6cc62d,0xa460ff,0xfee157,0x37d9ad,0x773beb]
        for i in 0..<32 {
            let a=rotation+Float(i)*2.39996
            let speed=1.3+Float(i*7%11)*0.32
            let rise=Float(i*13%17)*0.48-1.4
            let size=(0.15+Float(i%5)*0.054)*min(1,(Self.lifetime-t)*3.2)
            let p=center+P(sin(a),cos(a))*speed*t*(1-0.54*t)
            let initial=0.85+Float(i%4)*0.22
            let impactSpeed=sqrt(rise*rise+36*initial)
            let afterImpact=t-(rise+impactSpeed)/18
            let bounce=afterImpact>0 ? max(0,afterImpact*(0.32*impactSpeed-9*afterImpact)) : initial+rise*t-9*t*t
            let spin=t*Float(5+i%9)
            boxes.append(Box(p,floor+size+min(bounce,2.95),size,size,size,palette[i%6],a+spin,material:i%6==3 ? 4:0,pitch:spin))
        }
    }
}

struct Grenade {
    static let radius=Tuning.grenadeRadius
    var pos:P, height:Float
    var velocity:P
    var fuse:Double=2
    var landed=false
    var roll:Float=0, yaw:Float=0
    var rise:Float=6
    func draw(into boxes:inout [Box]){
        boxes.append(Box(pos,height,0.43,0.48,0.43,0x35583a,yaw,radius:0.16,pitch:roll))
        boxes.append(Box(pos,height,0.45,0.12,0.45,0xffb21a,yaw,radius:0.06,material:4,pitch:roll))
        let cap=pos+P(-sin(yaw),cos(yaw))*(0.27*sin(roll))
        boxes.append(Box(cap,height+0.27*cos(roll),0.18,0.12,0.18,0xff582b,yaw,material:4,pitch:roll))
    }
}

extension Game {
    func advanceGrenade(_ dt:Float){
        guard var shot=grenade else{return}
        // Substep to catch walls, narrow landings and targets between frames.
        let travel=min(dt,Float(shot.fuse))
        shot.fuse-=Double(dt)
        let count=max(1,Int(ceil(travel*100)))
        let step=travel/Float(count)
        for _ in 0..<count {
            var next=shot.pos+shot.velocity*step
            var y=shot.height+shot.rise*step-9*step*step
            shot.rise-=18*step
            let below=shot.height<Island.beachLevel
            func blocked(_ p:P)->Bool {
                if below {return !Sewer.fits(p,0.32)}
                if world.solidObstacle(p,0.21,y) {return true}
                return world.house(p)?.liftBlocks(from:shot.pos,height:shot.height,to:p,height:y,time:time) ?? false
            }
            if blocked(next) {
                // Reflect only the obstructed component on a glancing hit.
                let hitX=blocked(P(next.x,shot.pos.y))
                let hitZ=blocked(P(shot.pos.x,next.y))
                if hitX || !hitZ {shot.velocity.x *= -0.55}
                if hitZ || !hitX {shot.velocity.y *= -0.55}
                next=shot.pos
            }
            let house=below ? nil:world.house(next)
            let floor:Float
            var ceiling:Float=below ? Sewer.floor+3.5:.infinity
            if let b=house,b.inLift(b.local(next)) {
                floor=OfficeLift(b,time,OfficeLift.lane(b.local(next).y)).height
                ceiling=b.roof+4.1
            } else {
                floor=below ? Sewer.floor:(house?.surface(next,below:shot.height) ?? world.beachHeight(next))
                if let b=house,shot.height<b.roof,!b.stair(b.local(next)) {
                    ceiling=floor+b.storeyHeight-0.38
                }
            }
            if y>=ceiling {y=ceiling;shot.rise=min(0,shot.rise)}
            if y<=floor+0.24 {
                y=floor+0.24;shot.rise=0
                // Shed speed on landing, then coast about one unit on level ground.
                if !shot.landed {shot.velocity *= 0.4}
                else if shot.velocity != .zero {
                    let speed=length(shot.velocity)
                    shot.yaw=atan2(-shot.velocity.x,shot.velocity.y)
                    shot.roll+=length(next-shot.pos)/0.24
                    shot.velocity *= max(0,1-8*step/speed)
                }
                shot.landed=true
            } else {shot.landed=false}
            if shot.velocity != .zero && foes.contains(where:{$0.underground==below && length($0.pos-next)<0.7 && y >= $0.height && y <= $0.bodyBase(in:world,time:time)+2.4}) {
                shot.velocity = .zero;shot.rise=min(0,shot.rise)
            }
            shot.pos=next;shot.height=y
        }
        if shot.fuse<=0.0000001 {detonate(shot.pos,shot.height)}
        else {grenade=shot}
    }
    func detonate(_ p:P,_ height:Float){
        grenade=nil
        explosions.append(Explosion(impact:p,height:height,at:time))
        playSound?(.burst)
        for i in foes.indices.reversed(){
            let foe=foes[i]
            let exposed=foe.emergence(time)<1 ? foe.bodyBase(in:world,time:time)+2.2:2.2
            guard exposed>0 else{continue}
            let dy=height-foe.height
            // Measure to the zombie's body, excluding targets on other floors.
            let distance=hypot(length(foe.pos-p),max(0,max(-dy,dy-exposed)))
            guard abs(dy-1.1)<2.6,distance<Grenade.radius,
                  foe.underground==(height<Island.beachLevel),
                  (height<Island.beachLevel ? Sewer.clear(p,foe.pos):world.clear(p,foe.pos,min(height,foe.height+1))) else{continue}
            damageEnemy(i,min(10,Int(ceil((Grenade.radius-distance)*3))))
            if foes[i].hp<=0 {
                explosions.append(Explosion(foes.remove(at:i),at:time))
                kills+=1
            }
        }
    }
}

#if os(macOS)
func testGrenades(){
    let g=Game()
    g.testing=true;g.start()
    g.foes=[Zombie(P(0,-2)),Zombie(P(1,-2)),Zombie(P(0,-5)),Zombie(P(0,-9)),Zombie(P(0,-2))]
    g.foes[4].height=Building.rise
    g.cycleWeapon(1);g.shoot();g.shoot()
    precondition(g.bag.gun==Weapon.grenadeIndex && g.bag.ammo==2)
    g.mode = .pause;g.tick(2)
    precondition(g.grenade?.pos==g.pos)
    g.mode = .play
    for _ in 0..<119 {g.advanceGrenade(1/60)}
    precondition(g.grenade?.velocity == .zero && g.kills==0 && g.explosions.isEmpty)
    g.advanceGrenade(1/60)
    precondition(g.grenade==nil && g.kills==2 && g.foes.count==3)
    precondition(g.foes[0].hp<10 && g.foes[1].hp==10 && g.foes[2].hp==10)
    precondition(g.immobilized(g.foes[0]) && !g.immobilized(g.foes[1]))
    g.foes=[]
    g.grenade=Grenade(pos:g.pos,height:0.25,velocity:P(0,-10),rise:-1)
    g.advanceGrenade(0.1)
    let rolling=g.grenade!
    precondition(rolling.landed && rolling.roll>0 && rolling.velocity.y<0)
    g.advanceGrenade(0.7)
    let stopped=g.grenade!
    precondition(stopped.velocity == .zero && stopped.pos.y<rolling.pos.y)
    precondition((0.8...1.3).contains(length(stopped.pos-g.pos)))
    g.grenade=nil
    g.world.walls.append((P(0,4),0.5))
    g.grenade=Grenade(pos:g.pos,height:1.4,velocity:P(2,-10))
    g.advanceGrenade(0.2)
    precondition(g.grenade!.velocity==P(2,5.5) && g.grenade!.pos.y>4.7)
    g.grenade=nil
    g.foes=[Zombie(P(0,3))]
    g.cooldown=0;g.shoot();g.advanceGrenade(0.5)
    precondition(g.grenade!.velocity.y>0 && g.foes[0].hp==10)
    g.advanceGrenade(1.5)
    precondition(g.grenade==nil && g.foes[0].hp==10)
    g.bag.ammo=0;g.cooldown=0;g.shoot();precondition(g.grenade==nil)
    g.tab=1;g.bag.coins=5;g.buy(7);precondition(g.bag.ammo==0 && g.bag.coins==5)
    g.bag.coins=6;g.buy(7)
    precondition(g.bag.ammo==3 && g.bag.coins==0 && g.bag.rounds[0]==10)
    g.cooldown=0;g.shoot();g.start()
    precondition(g.bag.rounds[7]==3 && g.grenade==nil)
    print("Passed grenade rebounds, rolling, two-second fuse, splash damage, cover and inventory tests")
}
#endif
