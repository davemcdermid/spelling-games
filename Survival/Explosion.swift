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
    let velocity:P
    var rise:Float=6
    func draw(into boxes:inout [Box]){
        boxes.append(Box(pos,height,0.43,0.48,0.43,0x35583a,radius:0.16))
        boxes.append(Box(pos,height,0.45,0.12,0.45,0xffb21a,radius:0.06,material:4))
        boxes.append(Box(pos,height+0.27,0.18,0.12,0.18,0xff582b,material:4))
    }
}

extension Game {
    func advanceGrenade(_ dt:Float){
        guard var shot=grenade else{return}
        // Substep to catch walls, narrow landings and targets between frames.
        let count=max(1,Int(ceil(dt*100)))
        let step=dt/Float(count)
        for _ in 0..<count {
            let next=shot.pos+shot.velocity*step
            let y=shot.height+shot.rise*step-9*step*step
            shot.rise-=18*step
            let below=shot.height<Island.beachLevel
            if below ? (!Sewer.fits(next,0.32) || y>Sewer.floor+3.5) : world.solidObstacle(next,0.18,y) {
                detonate(shot.pos,shot.height);return
            }
            let house=below ? nil:world.house(next)
            if let b=house,b.liftBlocks(from:shot.pos,height:shot.height,to:next,height:y,time:time) {
                detonate(shot.pos,shot.height);return
            }
            if let b=house,b.inLift(b.local(next)) {
                let lift=OfficeLift(b,time,OfficeLift.lane(b.local(next).y))
                if y<=lift.height+0.2 || y>=b.roof+4.1 {detonate(shot.pos,shot.height);return}
            } else {
                let floor=below ? Sewer.floor:(house?.surface(next,below:shot.height) ?? world.beachHeight(next))
                if y<=floor+0.2 {
                    detonate(next,floor+0.2);return
                }
                if let b=house,shot.height<b.roof,!b.stair(b.local(next)),y>=floor+b.storeyHeight-0.38 {
                    detonate(next,shot.height);return
                }
            }
            if foes.contains(where:{$0.underground==below && length($0.pos-next)<0.7 && y >= $0.height && y <= $0.bodyBase(in:world,time:time)+2.4}) {
                detonate(next,y);return
            }
            shot.pos=next;shot.height=y
        }
        grenade=shot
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
    for _ in 0..<60 {g.advanceGrenade(1/60)}
    precondition(g.grenade==nil && g.kills==2 && g.foes.count==3)
    precondition(g.foes[0].hp<10 && g.foes[1].hp==10 && g.foes[2].hp==10)
    g.world.walls.append((P(0,4),0.5))
    g.foes=[Zombie(P(0,3))]
    g.cooldown=0;g.shoot();g.advanceGrenade(1)
    precondition(g.grenade==nil && g.foes[0].hp==10)
    g.bag.ammo=0;g.cooldown=0;g.shoot();precondition(g.grenade==nil)
    g.tab=1;g.bag.coins=5;g.buy(7);precondition(g.bag.ammo==0 && g.bag.coins==5)
    g.bag.coins=6;g.buy(7)
    precondition(g.bag.ammo==3 && g.bag.coins==0 && g.bag.rounds[0]==10)
    g.cooldown=0;g.shoot();g.start()
    precondition(g.bag.rounds[7]==3 && g.grenade==nil)
    print("Passed grenade impact, splash damage, cover and inventory tests")
}
#endif
