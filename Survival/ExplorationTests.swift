import simd
private func checkMansionOpenings(_ world:Island){
    let home=world.buildings.first{$0.use == .mansion}!
    var panes=0,jambs=0,lintels=0
    for box in world.blocks {
        let p=home.local(P(box.center.x,box.center.z))
        // The mansion faces west, so local width runs along world Z.
        let half=P(box.size.z,box.size.x)/2
        if box.style.y==5 && home.contains(P(box.center.x,box.center.z),margin:0.5) {
            panes+=1
            let extent=abs(p.y)==8 ? P(1.33,0.5):P(0.35,1.5)
            for (center,size) in Mansion.walls {
                let gap=simd_abs(p-center)-size/2-extent
                precondition(max(gap.x,gap.y)>0.05,"Window trim intersects a partition at \(p)")
            }
        }
        // Count visible faces at the jambs and soffit. Two materials in the
        // same plane flicker even when the door is perfectly passable.
        guard abs(p.y+8)<half.y else{continue}
        let low=box.center.y-box.size.y/2,high=box.center.y+box.size.y/2
        if low<home.storeyHeight+1.6 && high>home.storeyHeight+1.6 &&
            abs(abs(p.x)-half.x-1.65)<0.001 {jambs+=1}
        if abs(p.x)<half.x && abs(low-home.storeyHeight-3.2)<0.001 {lintels+=1}
    }
    precondition(panes==33 && jambs==2 && lintels==1)
    print("Passed mansion window clearance and balcony doorway checks")
}

func checkBoosterCycle(_ g:Game){
    precondition(g.bag.powerUps.contains(.sprint))
    g.pace=Pace()
    for second in 0..<120 {
        switch second%60 {
        case 0,34...59:precondition(g.movementSpeed==5 && g.boosterThrust==0)
        case 2,32:precondition(g.movementSpeed==8.5 && g.boosterThrust==0.5)
        case 4...30:precondition(g.movementSpeed==12 && g.boosterThrust==1)
        default:break
        }
        g.pace.advance(1)
    }
    g.pace.advance(10)
    g.pace.movingTime=0
    precondition(g.movementSpeed==5)
    g.pace=Pace()
    print("Passed two boosted walk/run cycles and acceleration from rest")
}

private func testPowerUps(){
    let g=Game()
    g.testing=true
    g.start(seed:1)
    g.tab=2
    g.bag.coins=PowerUp.allCases.reduce(0){$0+$1.info.price}
    func purchase(_ item:PowerUp){
        let before=g.bag
        g.buy(item.rawValue)
        precondition(g.bag.powerUps==before.powerUps.union([item]))
        precondition(g.bag.coins==before.coins-(before.powerUps.contains(item) ? 0:item.info.price))
    }
    g.pos=P(16,20)
    precondition(g.swimming && g.movementSpeed==3)
    let dryBag=g.bag
    g.beginFire()
    precondition(!g.keys.contains(" "))
    g.bag.gun=Weapon.grenadeIndex
    g.bag.ammo=2
    g.shoot()
    precondition(g.grenade==nil && g.bag.ammo==2 && g.cooldown==0)
    g.bag=dryBag
    purchase(.swim)
    purchase(.rapidFire)
    precondition(g.movementSpeed==3.75)
    g.pos=P(0,6)
    g.shoot()
    precondition(abs(g.cooldown*1.2-g.weapon.delay)<0.001)
    purchase(.ammoRig)
    let ammo=g.bag.ammo
    for _ in 0..<3 {g.cooldown=0;g.shoot()}
    precondition(g.bag.ammo==ammo-2)
    g.parachute=true
    precondition(g.movementSpeed==8)
    g.parachute=false
    purchase(.highJump)
    g.jump()
    var peak:Float=0
    for _ in 0..<180 {
        g.advancePlayer(.zero,1.0/60)
        peak=max(peak,g.feet)
    }
    precondition(peak>3 && g.feet==0)
    purchase(.sprint)
    checkBoosterCycle(g)
    g.pace.advance(5)
    precondition(g.movementSpeed==12)
    g.parachute=true
    precondition(g.movementSpeed==8 && g.boosterThrust==0)
    g.parachute=false
    g.pos=P(16,20)
    precondition(g.movementSpeed==3.75 && g.boosterThrust==0)
    g.pos=P(0,6)
    purchase(.shield)
    let hp=g.hp
    g.takeHit()
    precondition(g.hp==hp && g.shieldReadyAt==12)
    purchase(.swim);purchase(.shield)
    g.time=3;g.takeHit()
    precondition(g.hp==hp-Tuning.Enemies.damage)
    g.time=12;g.takeHit()
    precondition(g.hp==hp-Tuning.Enemies.damage && g.shieldReadyAt==24)
    purchase(.flight)
    precondition(g.bag.coins==0)
    g.pos=g.world.mansionCenter
    precondition(!g.canFly)
    g.pos=P(0,6)
    g.jump()
    precondition(!g.flying && g.verticalSpeed>Tuning.Player.jumpSpeed)
    g.advancePlayer(.zero,0.1)
    precondition(g.canFly)
    g.jump()
    precondition(g.flying && g.parachute && g.movementSpeed==10)
    let home=g.world.buildings.first{$0.use == .mansion}!
    let entrance=home.point(P(0,9.5))
    let approach=g.walk(entrance,-home.front*3,0,0.5,player:true)
    precondition(!home.contains(approach.0))
    for _ in 0..<30 {g.advancePlayer(.zero,1.0/30)}
    g.jump()
    for _ in 0..<31 {g.advancePlayer(.zero,1.0/30)}
    precondition(!g.flying && g.parachute && g.feet>5.9)
    for _ in 0..<100 {g.advancePlayer(.zero,1.0/30)}
    precondition(!g.flying && !g.parachute && g.feet==0)
    precondition(g.bag.powerUps==Set(PowerUp.allCases))
    precondition(Teammate(g).powerUps==g.bag.powerUps && g.shieldStatus != nil)
    func parts(_ powers:Set<PowerUp>)->Int {
        var count=0
        let capture:PlayerGear.DrawPart={_,_,_,w,h,d,_,_,_,_ in
            precondition(w>0 && h>0 && d>0)
            count+=1
        }
        PlayerGear.draw(powers,open:false,thrust:0,time:0,part:capture)
        if powers.contains(.highJump) {
            for x:Float in [-0.205,0.205] {PlayerGear.springBoot(x,P(0.14,0),0.3,capture)}
        }
        return count
    }
    let counts=PowerUp.allCases.map{parts([$0])}
    precondition(counts.allSatisfy{$0>0} && parts(g.bag.powerUps)==counts.reduce(0,+))
    g.startRun(seed:1)
    precondition(g.bag.powerUps.isEmpty && g.shieldReadyAt==0 && !g.flying)
    print("Passed stackable power-ups, equipment, recharge and round reset checks")
}

private func testDogBite(){
    let g=Game()
    g.testing=true;g.start(seed:1);g.spawn=1000;g.effects=false
    g.dog.state = .following
    g.dog.position=g.pos+P(0,4)
    g.updateDog(0.1)
    precondition(g.dog.moving)
    let phase=g.dog.gaitPhase
    g.time+=0.1;g.updateDog(0.1)
    precondition(!g.dog.moving && g.dog.gaitPhase==phase)
    g.dog.position.y+=0.000001
    g.updateDog(0.1)
    precondition(!g.dog.moving && g.dog.gaitPhase==phase)
    let victim=g.pos+P(0,-1)
    g.dog.state = .waiting
    g.dog.position=victim+P(0,-1.1)
    g.foes=[Zombie(victim),Zombie(g.pos+P(2,-2))]
    let player=g.pos
    g.pos+=P(0,8);g.updateDog(0.1)
    precondition(!g.dog.following && g.dog.heldZombie==nil)
    g.pos=player;g.tick(0.1)
    let id=g.foes[0].id
    precondition(g.dog.following && g.dog.heldZombie==id && g.hp==Tuning.Player.startingHP)
    precondition(g.foes[1].pos != player+P(2,-2))
    g.foes.removeLast()
    let end=g.dog.releaseAt
    precondition(end==g.time+15)
    g.mode = .pause;g.tick(20);g.mode = .play
    precondition(g.time+15==end)
    g.time=end-0.2;g.tick(0.1)
    precondition(g.foes[0].pos==victim && g.foes[0].hp==Zombie.maxHP && g.hp==Tuning.Player.startingHP)
    var remote=Companion()
    DogFrame(g.dog,time:g.time).apply(to:&remote)
    precondition(remote.heldZombie==id && remote.position==g.dog.position && !remote.moving && remote.gaitPhase==g.dog.gaitPhase)
    g.time=end;g.updateDog(0.1)
    precondition(g.dog.heldZombie==nil)
    g.time=end+14.99;g.updateDog(0.1)
    precondition(g.dog.heldZombie==nil)
    g.time=end+15;g.updateDog(0.1)
    precondition(g.dog.heldZombie==id)
    g.foes=[Zombie(victim)];g.updateDog(0.1)
    precondition(g.dog.heldZombie==nil && g.dog.nextBite==g.time+15)
    g.time+=15;g.updateDog(0.1)
    precondition(g.dog.heldZombie==g.foes[0].id)
    g.pos+=P(0,20);g.updateDog(0.1)
    precondition(!g.dog.following && g.dog.heldZombie==nil)
    print("Passed dog hold, damage prevention, pause, cooldown and release checks")
}

private func testHitStun(){
    let g=Game()
    g.testing=true;g.start(seed:1);g.spawn=1000
    let victim=g.pos+g.forward*1.1
    g.foes=[Zombie(victim)]
    g.shoot()
    precondition(g.foes[0].stunnedUntil==1)
    g.tick(0.75)
    precondition(g.foes[0].pos==victim && g.hp==Tuning.Player.startingHP)
    g.equip(Weapon.batIndex);g.shoot()
    precondition(g.foes[0].stunnedUntil==1.75 && g.foes[0].hp==8)
    g.mode = .pause;g.tick(5);g.mode = .play
    g.tick(0.99)
    precondition(g.foes[0].pos==victim && g.hp==Tuning.Player.startingHP)
    g.tick(0.02)
    precondition(!g.immobilized(g.foes[0]) && g.hp<Tuning.Player.startingHP)
    print("Passed one-second hit stun, refresh, pause and attack recovery checks")
}

func testExploration(){
    testHitStun()
    testDogBite()
    testPowerUps()
    do {
        let drop=Game()
        drop.testing=true
        for fps in [30,60,120] {
            drop.startRun(seed:1)
            let origin=drop.pos,dt=1/Float(fps)
            precondition(drop.parachute && drop.feet==9 && drop.cameraDistance()>1.85)
            drop.mode = .pause;drop.tick(dt)
            precondition(drop.feet==9)
            drop.mode = .play
            if fps==60 {drop.keys.insert("w")}
            for count in [3,2,1] {
                precondition(drop.launchCount==count && drop.parachute && !drop.showingGo)
                for _ in 0..<fps {drop.tick(dt)}
                precondition(drop.time==0 && abs(drop.feet-Float(count-1)*3)<0.001)
                if fps==60 && count==3 {precondition(drop.pos.y<origin.y-4);drop.keys.removeAll()}
            }
            precondition(drop.showingGo && !drop.parachute && drop.feet==0 && drop.verticalSpeed==0)
            if fps != 60 {precondition(drop.pos==origin)}
            drop.jump()
            precondition(drop.verticalSpeed>0)
        }
        print("Passed parachute start, steering, pause and landing checks")
    }
    do {
        let flyer=Game()
        flyer.parachute=true;flyer.jumpHeight=9;flyer.yaw=0.7
        var palettes=Set<Set<Int>>()
        for power in PowerUp.allCases {
            flyer.bag.powerUps=[power]
            var gear=[Box]()
            flyer.drawGear(into:&gear)
            precondition(!gear.isEmpty && gear.allSatisfy{$0.center.y>flyer.feet && $0.size.x>0 && $0.size.y>0 && $0.size.z>0})
            palettes.insert(Set(gear.map{Int($0.size.w)}))
        }
        precondition(palettes.count==PowerUp.allCases.count)
        flyer.parachute=false
        var landed=[Box]()
        flyer.drawGear(into:&landed)
        precondition(landed.isEmpty)
        print("Passed all seven parachute designs and landing cleanup")
    }
    var traffic=CityCar(center:P(20,-28),paint:0,distance:15)
    do {
        var parts=[Box]()
        traffic.draw(into:&parts)
        let split=Box.groupByMesh(&parts)
        precondition(split>0 && split<parts.count)
        precondition(parts[..<split].allSatisfy{$0.style.x>0})
        precondition(parts[split...].allSatisfy{$0.style.x==0})
        print("Passed car mesh grouping checks")
    }
    for (region,left) in [("GB",true),("AU",true),("JP",true),("US",false),("FR",false)] {
        traffic.keepLeft=CityCar.drivesOnLeft(region)
        let distance=left ? 4*CityCar.quarter-15:15
        let (point,heading)=traffic.pose(distance)
        precondition(point.y > -48 && heading.x == (left ? -1:1))
        precondition(dot(traffic.pose(distance+0.1).0-point,heading)>0)
    }
    do {
        let driver=Game()
        driver.testing=true;driver.start()
        var car=CityCar(center:P(20,-28),paint:0,distance:15,keepLeft:false)
        let (center,axis)=car.pose(car.distance)
        driver.world.traffic=[car]
        precondition(Set(Sewer.covers).count==4 && !Sewer.scenery.isEmpty)
        for (i,c) in Sewer.covers.enumerated() {
            precondition(!driver.world.blocked(c,0.45))
            driver.pos=c
            driver.useTraversal()
            driver.advancePlayer(P(3,0),0.9)
            precondition(driver.pos==c && abs(driver.ground+4)<0.01)
            driver.useTraversal()
            driver.advancePlayer(.zero,1)
            precondition(driver.underground && driver.ground==Sewer.floor && driver.ladder==nil)
            let next=Sewer.covers[(i+1)%4]
            driver.advancePlayer(next-c,1)
            precondition(length(driver.pos-next)<0.01)
            driver.useTraversal()
            driver.advancePlayer(.zero,2)
            precondition(!driver.underground && driver.ground==0 && driver.pos==next)
        }
        precondition(Sewer.walk(P(0,-48),P(40,0)).x>39.99)
        precondition(Sewer.walk(P(0,-48),P(0,-40)).y < -87.99)
        precondition(Sewer.walk(P(16,-48),P(0,20)).y < -46)
        print("Passed sewer loop, wall and ladder checks")
        let beacon=Lighthouse.center
        driver.pos=beacon+P(0,6)
        func go(_ offset:P) {
            let goal=beacon+offset
            driver.advancePlayer(goal-driver.pos,0.02)
            precondition(length(driver.pos-goal)<0.01,"Lighthouse blocked at "+String(describing:driver.pos-beacon)+" heading to "+String(describing:offset))
        }
        go(P(0,2))
        for direction in [1,-1] {
            for i in 0...288 {
                let step=direction==1 ? i:288-i
                let angle=Float(step)*Float.pi/48
                go(P(sin(angle),cos(angle))*2)
                precondition(abs(driver.ground-Float(step)*0.05)<0.01)
            }
            if direction==1 {
                go(P(1,2))
                go(P(1,3.8))
                driver.yaw=0
                precondition(driver.cameraDistance()>1.85)
                driver.jump()
                for _ in 0..<18 {driver.advancePlayer(.zero,0.02)}
                precondition(driver.jumpHeight>Lighthouse.railHeight)
                for _ in 0..<32 {driver.advancePlayer(.zero,0.02)}
                precondition(driver.ground==Lighthouse.top && driver.jumpHeight==0)
                driver.advancePlayer(P(0,2),0.02)
                precondition(driver.ground==Lighthouse.top && driver.pos.y-beacon.y<4)
                go(P(1,2))
                go(P(0,2))
            }
        }
        go(P(0,6))
        precondition(driver.ground==0)
        driver.pos=beacon+P(0,3.8);driver.ground=Lighthouse.top
        driver.jump()
        for _ in 0..<31 {driver.advancePlayer(P(0,0.1),0.02)}
        precondition(driver.ground==0 && driver.parachute && driver.feet>Lighthouse.top)
        for _ in 0..<300 {driver.advancePlayer(.zero,0.02)}
        precondition(driver.feet==0 && !driver.parachute)
        driver.pos=beacon+P(6,0)
        driver.advancePlayer(P(-6,0),0.02)
        precondition(driver.pos.x>3.8)
        for side in [axis,-axis,P(0,1),P(0,-1)] {
            driver.pos=center+side*3
            driver.advancePlayer(-side*6,0.05)
            precondition(dot(driver.pos-center,side)>1 && !car.overlaps(driver.pos))
        }
        car.advance(2,player:.zero,feet:0,npcs:[center+axis*2.8])
        precondition(car.distance==15)
        let crossing=driver.walk(center+P(0,3),P(0,-6),0,avoidingFurniture:true).0
        precondition(crossing.y>center.y && !car.overlaps(crossing))
        for left in [false,true] {
            for sign:Float in [-1,1] {
                let x:Float=(left ? 20:-20)*sign
                let side:Float=sign>0 ? 1:3
                var approach=CityCar(center:P(x,-48-sign*20),paint:0,distance:side*CityCar.quarter+(left ? -2:28),keepLeft:left)
                approach.advance(1,player:.zero,feet:0,red:true)
                let stop=approach.distance
                let (point,forward)=approach.pose(stop)
                precondition(abs(point.x)<2 && abs(abs(point.y+48)-6.1)<0.21)
                approach.advance(1,player:.zero,feet:0,red:true)
                precondition(approach.distance==stop)
                approach.advance(1,player:.zero,feet:0,npcs:[point+forward*3])
                precondition(approach.distance==stop)
                approach.advance(1,player:.zero,feet:0)
                precondition(approach.distance != stop)
            }
        }
        car.advance(0.05,player:center+axis*2.8,feet:0)
        precondition(car.distance==15)
        car.advance(0.05,player:center-axis*3,feet:0)
        precondition(car.distance>15)
        driver.pos=center;driver.jumpHeight=2;driver.verticalSpeed = -3
        driver.advancePlayer(.zero,0.1)
        precondition(driver.feet==CityCar.roofHeight)
        driver.advancePlayer(axis*3,0.05)
        precondition(!car.overlaps(driver.pos) && driver.feet<CityCar.roofHeight)
        car.distance=30+3.5*Float.pi/4
        let (turn,tangent)=car.pose(car.distance)
        precondition(car.overlaps(turn+tangent*2) && !car.overlaps(turn+P(-tangent.y,tangent.x)*2))
        print("Passed car collision, yielding, turning and landing checks")
    }
    do {
        let g=Game()
        g.testing=true;g.start();g.spawn=1000;g.hp=g.maxHP
        let roads=g.world.streets.filter{(-88 ... -8).contains($0.y) && abs($0.x)<=120}
        precondition(roads==Sewer.cells)
        g.ground=Sewer.floor
        g.pos=P(16,-48)
        g.yaw = .pi/2
        precondition(g.cameraDistance()==3.25)
        g.yaw=0
        precondition(g.cameraDistance()>1 && g.cameraDistance()<1.7)
        for point in [P(16,-48),P(1.35,-46.65),P(-80,-8),P(40,-88)] {
            g.pos=point
            for i in 0..<72 {
                g.yaw=Float(i)*Float.pi/36
                let eye=point+g.cameraDirection*g.cameraDistance()
                precondition(Sewer.clear(point,eye,pad:0.2),"Sewer camera passed through a wall")
            }
        }
        g.ground=0
        let access=Sewer.covers[0]
        g.pos=access
        g.foes=[Zombie(access+P(4,0))]
        g.useTraversal()
        for _ in 0..<140 {g.tick(0.05)}
        precondition(g.cameraDistance()>0 && g.cameraDistance()<1.55 && g.foes[0].height==Sewer.floor && g.hp<g.maxHP)
        g.useTraversal()
        for _ in 0..<82 {g.tick(0.05)}
        precondition(!g.underground && !g.foes[0].underground)
        g.pos=P(-80,-48);g.ground=Sewer.floor;g.yaw=0
        var z=Zombie(g.pos+P(0,-5))
        z.height=Sewer.floor
        g.foes=[Zombie(g.pos+P(0,-2)),z]
        g.bag.gun=0
        let ammo=g.bag.ammo
        g.shoot()
        precondition(g.bag.ammo==ammo-1 && g.foes[1].hp<Zombie.maxHP && g.foes[0].hp==Zombie.maxHP)
        let corner=P(-80,-48)
        g.pos=corner+P(6,0)
        g.yaw = -.pi/4
        z.pos=corner-P(0,6)
        g.foes=[z]
        precondition(g.target()==nil && !Sewer.clear(g.pos,z.pos))
        for _ in 0..<140 {g.tick(0.05)}
        precondition(g.foes[0].pos.y>corner.y-1.5)
        g.foes=[z]
        g.grenade=Grenade(pos:g.pos,height:g.feet+1.4,velocity:g.forward*10)
        g.advanceGrenade(2)
        precondition(g.grenade==nil && g.foes[0].hp==Zombie.maxHP)
        g.pos=corner+P(0,1)
        g.grenade=Grenade(pos:g.pos,height:g.feet+1.4,velocity:P(0,-10))
        g.advanceGrenade(2)
        precondition(g.grenade==nil && (g.foes.first?.hp ?? 0)<Zombie.maxHP)
        print("Passed sewer roads, pursuit, camera and combat checks")
    }
    do {
        // Escaping this pocket requires walking away from the player first.
        let trapped=Game()
        trapped.testing=true;trapped.start();trapped.spawn=999;trapped.hurt=999
        trapped.pos=P(0,-5)
        trapped.foes=[Zombie(P(0,1))]
        trapped.world.traffic=[]
        trapped.world.walls=[]
        for x in -3...3 {trapped.world.walls.append((P(Float(x),0),0.5))}
        for y in 1...3 {
            for side:Float in [-3,3] {trapped.world.walls.append((P(side,Float(y)),0.5))}
        }
        var escaped=false
        for _ in 0..<450 {
            trapped.tick(0.05)
            let point=trapped.foes[0].pos
            precondition(!trapped.world.blocked(point,0.45))
            if point.y>3.9 {escaped=true}
            if length(point-trapped.pos)<1.2 {break}
        }
        precondition(escaped && length(trapped.foes[0].pos-trapped.pos)<1.2,
                     "Failed to escape pocket at "+String(describing:trapped.foes[0].pos))
        print("Passed zombie alternate route around enclosing walls")
    }
    do {
        let crowd=Game()
        crowd.testing=true;crowd.start();crowd.spawn=999;crowd.hurt=999
        let gap=Tuning.Enemies.separation
        func separated(){
            for i in crowd.foes.indices {
                let a=crowd.foes[i]
                for b in crowd.foes.prefix(i) where abs(a.height-b.height)<Tuning.Enemies.bodyHeight {
                    precondition(length(a.pos-b.pos)>=gap-0.0001,"Zombie overlap at "+String(describing:a.pos))
                }
            }
        }
        // A blocked zombie stays in place while a follower tries to pass.
        let room=crowd.world.buildings[0]
        let door=room.point(P(0,room.halfDepth-0.15))
        crowd.foes=[Zombie(door),Zombie(door+room.front*2)]
        crowd.moveZombie(1,by: -room.front*3)
        separated()
        precondition(crowd.foes[0].pos==door && !crowd.zombieSpace(door,0))
        precondition(crowd.zombieSpace(door,Building.rise))
        crowd.pos=room.point(P(0,3))
        for _ in 0..<140 {crowd.tick(0.05);separated()}
        let c=Sewer.covers[0]
        crowd.pos=c;crowd.foes=[Zombie(c),Zombie(c+P(1.5,0)),Zombie(c+P(3,0))]
        crowd.useTraversal()
        for _ in 0..<130 {
            crowd.tick(0.05)
            separated()
            precondition(crowd.foes.filter{$0.ladder != nil}.count<=1)
        }
        crowd.pos=c-P(0,14)
        for _ in 0..<240 {crowd.tick(0.05);separated()}
        precondition(crowd.foes.allSatisfy{$0.height==Sewer.floor},String(describing:crowd.foes.map{($0.pos,$0.height)}))
        crowd.foes=[Zombie(P(8,-48)),Zombie(P(10,-48))]
        for i in crowd.foes.indices {crowd.foes[i].height=Sewer.floor}
        crowd.foes[1].recoil=0.2
        crowd.moveZombie(1,by:P(-5,0))
        separated()
        precondition(crowd.foes[1].pos.x>9)
        print("Passed zombie separation, doorway, ladder and recoil checks")
    }
    do {
        let chase=Game()
        chase.testing=true;chase.start();chase.spawn=999
        for kind in [Furnishing.Kind.chair,.swivelChair] {
            let i=chase.world.furniture.firstIndex{$0.kind==kind && $0.base==0}!
            let chair=chase.world.furniture[i],axis=chair.room.across
            chase.pos=chair.position+axis*4
            chase.foes=[Zombie(chair.position-axis*1.1)]
            for _ in 0..<12 {chase.tick(0.05)}
            let tipped=chase.world.furniture[i]
            precondition(tipped.fall==P(1,0) && tipped.half.x>chair.half.x)
            precondition(dot(tipped.position-chase.foes[0].pos,axis)>=tipped.half.x+0.449)
            var parts=[Box]()
            tipped.draw(into:&parts,time:chase.time+1)
            for box in parts {
                let bounds=CameraObstacle(box)
                precondition(bounds.bottom>=tipped.base-0.001 && bounds.top<tipped.base+1)
                let d=tipped.room.local(bounds.center)-tipped.offset
                let size=tipped.room.front.x==0 ? bounds.halfSize:P(bounds.halfSize.y,bounds.halfSize.x)
                precondition(abs(d.x)+size.x<=tipped.half.x+0.001 && abs(d.y)+size.y<=tipped.half.y+0.001)
            }
            chase.moveZombie(0,by:axis*0.15)
            precondition(chase.world.furniture[i].fellAt==tipped.fellAt && chase.world.furniture[i].offset.x>tipped.offset.x)
        }
        let i=chase.world.furniture.firstIndex{$0.kind == .table && $0.base==0}!
        let table=chase.world.furniture[i],axis=table.room.across
        chase.pos=table.position+axis*(table.half.x+0.46)
        chase.foes=[Zombie(table.position-axis*(table.half.x+0.46))]
        chase.moveZombie(0,by:axis*0.15)
        precondition(chase.world.furniture[i].offset==table.offset)
        chase.pos+=axis*2
        chase.moveZombie(0,by:axis*0.15)
        precondition(chase.world.furniture[i].offset.x>table.offset.x && chase.world.furniture[i].fall == .zero)
        print("Passed zombie furniture pushes and toppled chair geometry checks")
    }
    do {
        let swimmer=Game()
        swimmer.testing=true;swimmer.start()
        var cues=[Cue]()
        swimmer.playSound={cues.append($0)}
        swimmer.pos=P(16,13.9)
        swimmer.advancePlayer(P(0,0.2),0.02)
        precondition(swimmer.jumpHeight>0 && swimmer.verticalSpeed>0)
        for _ in 0..<45 {swimmer.advancePlayer(P(0,0.05),0.02)}
        precondition(swimmer.swimming && swimmer.immersion==1 && cues == [.splash])
        var spray=[Box]()
        swimmer.splash?.draw(into:&spray)
        precondition(spray.count>28 && spray.contains{$0.center.y>0})
        for _ in 0..<60 {swimmer.advancePlayer(P(0,-0.05),0.02)}
        precondition(swimmer.climbingOut && swimmer.immersion>0 && swimmer.immersion<1)
        for _ in 0..<36 {swimmer.advancePlayer(.zero,0.02)}
        precondition(swimmer.immersion==0 && !swimmer.climbingOut && swimmer.splash==nil)
        swimmer.pos=P(0,8)
        for _ in 0..<240 {swimmer.advancePlayer(P(0,0.1),0.02)}
        precondition(swimmer.pos.y>31 && swimmer.feet==0 && cues == [.splash])
        swimmer.pos=P(0,Island.pierEnd-0.4);swimmer.yaw = .pi
        swimmer.advancePlayer(P(0,1),0.02)
        precondition(swimmer.pos.y<Island.pierEnd)
        swimmer.jump()
        for _ in 0..<62 {swimmer.advancePlayer(.zero,0.02)}
        precondition(swimmer.swimming && swimmer.pos.y>Island.pierEnd && cues == [.splash,.splash])
        swimmer.advancePlayer(P(5,0),0.02)
        swimmer.advancePlayer(P(0,-35),0.02)
        precondition(!swimmer.swimming && swimmer.climbingOut)
        print("Passed pier jump, splash and swim back to shore")
        print("Passed water entry, splash, climb-out and dry bridge checks")
    }
    do {
        let g=Game()
        g.testing=true;g.start();g.spawn=10000;g.hurt=10000
        let center=Lighthouse.center
        func follow(_ goal:P,_ height:Float,_ wall:Bool) {
            g.pos=center+goal;g.ground=height
            var scaled=false
            for _ in 0..<1100 {
                g.tick(0.05)
                let z=g.foes[0]
                if z.lighthouseWall != nil {scaled=true}
                if length(z.pos-g.pos)<1.1 && abs(z.height-height)<0.5 {
                    precondition(scaled==wall)
                    return
                }
            }
            let z=g.foes[0]
            fatalError("Lighthouse chase stuck at "+String(describing:(z.pos-center,z.height,goal,height)))
        }
        g.foes=[Zombie(center+P(0,8))]
        follow(P(-3.55,-3.55),Lighthouse.top,false)
        follow(P(0,7),0,false)
        for side in [P(8,0),P(-8,0),P(0,-8)] {
            g.foes=[Zombie(center+side)]
            follow(P(2,2),Lighthouse.top,true)
        }
        for n in [P(1,0),P(-1,0),P(0,-1)] {
            for i in 0..<6 {
                let y=1.2+Float(i)*2.4
                for j in 0..<(3*Lighthouse.steps) where Lighthouse.windowFits(n,y) {
                    let angle=(Float(j)+0.5)*2*Float.pi/Float(Lighthouse.steps)
                    if dot(P(sin(angle),cos(angle)),n)>0.96 {
                        let tread=Float(j+1)*Lighthouse.turn/Float(Lighthouse.steps)
                        precondition(tread<y-0.7 || tread>y+0.82)
                    }
                }
            }
        }
        let beam=Lighthouse.beam(0,night:1),quarter=Lighthouse.beam(2,night:1)
        precondition(beam==Lighthouse.beam(8,night:1) && beam.z>0.98 && quarter.x>0.98)
        precondition(beam.w>10*Lighthouse.beam(0,night:0).w)
        print("Passed lighthouse stair, exterior pursuit, window and beam checks")
    }
    let seasons:[Season]=[.winter,.winter,.spring,.spring,.spring,.summer,.summer,.summer,.autumn,.autumn,.autumn,.winter]
    for month in 1...12 {
        precondition(Season.calendarSeason(month:month,southern:false)==seasons[month-1])
        precondition(Season.calendarSeason(month:month,southern:true)==seasons[(month+5)%12])
    }
    // Each ground cell must have exactly one owner, including road shoulders.
    let roads=Island(seed:17)
    // Compare indexed queries against the original exhaustive bounds test.
    let all=roads.blocks.prefix(roads.cameraBlockCount).map(CameraObstacle.init).filter{$0.top>0.92}
    var checked=0,queries=0
    for x in stride(from:-120,through:120,by:12) {
        for z in stride(from:-96,through:96,by:12) {
            let a=P(Float(x),Float(z)),b=a+P(-4.8,2.35)
            let low=simd_min(a,b)-P(repeating:0.23),high=simd_max(a,b)+P(repeating:0.23)
            func overlaps(_ box:CameraObstacle)->Bool {
                let minPoint=box.center-box.halfSize,maxPoint=box.center+box.halfSize
                return minPoint.x<=high.x && minPoint.y<=high.y && maxPoint.x>=low.x && maxPoint.y>=low.y
            }
            let expected=all.filter(overlaps)
            var found=Set<SIMD4<Float>>()
            let _=roads.obstacles.contains(from:a,to:b,padding:0.23){ box in
                checked+=1
                if overlaps(box) {found.insert(V(box.center.x,box.center.y,box.bottom,box.top))}
                return false
            }
            precondition(found==Set(expected.map{V($0.center.x,$0.center.y,$0.bottom,$0.top)}))
            queries+=1
        }
    }
    precondition(checked<queries*all.count)
    print("Obstacle checks per query:",checked/queries,"vs",all.count,"across",queries,"locations")
    var groundCells=[P:Int]()
    for block in roads.blocks where block.center.y == -1 && block.size.y==2 {
        let origin=P(block.center.x,block.center.z)-P(block.size.x,block.size.z)/2
        for x in 0..<Int(block.size.x) {
            for z in 0..<Int(block.size.z) {
                let cell=origin+P(Float(x),Float(z))
                precondition(groundCells[cell]==nil)
                groundCells[cell]=Int(block.size.w)
            }
        }
    }
    for (cell,paint) in roads.streetCoverage() {precondition(groundCells[cell]==paint)}
    precondition(groundCells[P(2,-28)]==0x535c73 && groundCells[P(3,-28)] != 0x535c73)
    precondition(groundCells[P(0,8)]==0x535c73 && groundCells[P(4,8)]==0xd2a067)
    print("Passed road width, path junction and terrain overlap checks")
    do {
        let shooter=Game()
        shooter.testing=true;shooter.start()
        shooter.foes=[Zombie(shooter.pos+P(0,-30))]
        precondition(shooter.target()==0)
        shooter.foes[0].height=9
        precondition(shooter.target()==nil)
        shooter.aimVertical(atan(9.0/30)/Tuning.Player.tiltSensitivity)
        precondition(shooter.target()==0)
        shooter.shoot()
        precondition(shooter.foes[0].hp==Zombie.maxHP-shooter.weapon.damage)
        shooter.foes[0].height=0
        precondition(shooter.target()==nil)
        shooter.ground=9;shooter.levelView()
        shooter.aimVertical(-atan(9.0/30)/Tuning.Player.tiltSensitivity)
        precondition(shooter.target()==0)
        shooter.ground=0;shooter.levelView()
        shooter.foes[0].pos.x=1.4
        precondition(shooter.shotTarget(assist:0)==nil && shooter.shotTarget(assist:0.04)?.index==0)
        shooter.foes[0].pos=shooter.pos+P(0,-33)
        precondition(shooter.target()==nil)
        shooter.foes=[Zombie(shooter.pos+P(0,-30))]
        shooter.world.obstacles=ObstacleGrid([CameraObstacle(Box(shooter.pos+P(0,-15),2,4,4,1,0))])
        precondition(shooter.target()==nil)
        print("Passed long-range, tilted shot, cover and aim assistance checks")
        shooter.world=Island(seed:1)
        for kind in [Furnishing.Kind.table,.desk] {
            let item=shooter.world.furniture.first{$0.kind==kind && $0.base==0}!
            let axis=item.room.across
            // Cross the tabletop from the wall side, clear of the monitor.
            shooter.pos=item.position-axis*2+item.room.front*0.2
            shooter.yaw=atan2(axis.x,-axis.y)
            shooter.foes=[Zombie(shooter.pos+axis*4)]
            for scoped in [false,true] {
                shooter.scoped=scoped
                shooter.cooldown=0
                let hp=shooter.foes[0].hp
                shooter.shoot()
                precondition(shooter.foes[0].hp==hp-shooter.weapon.damage,"Level shot over furniture missed")
            }
            // A rising ray clips the front of the head before it passes above the centre.
            shooter.scopePitch=atan(1.08/4)
            precondition(shooter.target()==0,"Shot over furniture missed the exposed head")
            shooter.scopePitch=atan(1.5/4)
            precondition(shooter.target()==nil)
            shooter.scoped=false
        }
    }
    let menu=Game()
    precondition(menu.seasonChoice == .auto && menu.season == Season.current)
    menu.seasonChoice = .autumn;menu.start()
    precondition(menu.season == .autumn)
    let seed=menu.world.seed
    menu.mode = .pause;menu.seasonChoice = .winter
    precondition(menu.season == .winter && menu.world.seed==seed)
    menu.seasonChoice = .auto;precondition(menu.season == Season.current)
    precondition(Daylight(0).sun==Daylight(300).sun)
    precondition(Daylight(75).sun.w==1 && Daylight(75).moon.w==0)
    precondition(Daylight(225).sun.w==0 && Daylight(225).moon.w==1)
    precondition(Daylight(150).shadow.z>0.99 && Daylight(0).sun.x>0 && Daylight(150).sun.x<0)
    let nightGrid=LightGrid(menu.world)
    precondition(MemoryLayout<LightGrid.Cell>.stride==4*MemoryLayout<V>.stride)
    for side:Float in [-1,1] {
        let avenue=menu.world.streetLights.filter{$0.x*side>0 && (-88 ... -8).contains($0.z)}
        precondition(avenue.count==6)
        for (a,b) in zip(avenue,avenue.dropFirst()) {
            precondition((12...16).contains(b.z-a.z))
        }
    }
    for lamp in menu.world.streetLights {
        precondition(!Lighthouse.near(P(lamp.x,lamp.z)))
        for delta in [P.zero,P(-5.8,0),P(5.8,0),P(0,-5.8),P(0,5.8)] {
            let cell=nightGrid.cells[LightGrid.index(P(lamp.x,lamp.z)+delta)]
            precondition((lamp.x<0 ? cell.left:cell.right)==lamp)
        }
    }
    checkMansionOpenings(menu.world)
    let fixtures=menu.world.blocks.filter{$0.style.y==7}
    for house in menu.world.buildings {
        let sample=house.use == .church ? house.center+P(5,0):house.center+P(5.6,-5.6)
        let cell=nightGrid.cells[LightGrid.index(sample)]
        if house.use == .church {
            for bay in house.lightingCenters {
                let light=nightGrid.cells[LightGrid.index(bay)].ceiling
                precondition(P(light.x,light.z)==bay+house.vector(Building.lightOffset))
            }
        }
        precondition(cell.room.z==house.roof)
        for level in 0..<house.floors {
            let y=Float(level)*house.storeyHeight+cell.ceiling.y
            precondition(fixtures.contains{abs($0.center.y-y)<0.001 && $0.center.x==cell.ceiling.x && $0.center.z==cell.ceiling.z})
        }
    }
    for tick in 0..<500 {
        let rats=Sewer.rats(at:Float(tick)/5)
        precondition(rats.count==10)
        for (i,rat) in rats.enumerated() {
            precondition(rats.prefix(i).allSatisfy{length($0.pos-rat.pos)>1})
        }
        precondition(rats.allSatisfy{Sewer.fits($0.pos,0.5)})
    }
    var neighbourhood=menu.world
    let startGuide=neighbourhood.guides[0].pos
    neighbourhood.guides[0].direction=P(0,1)
    neighbourhood.guides[0].remaining=1
    neighbourhood.wander(0.1,player:nil)
    precondition(neighbourhood.guides[0].pos != startGuide)
    let paused=neighbourhood.guides[0].pos
    for _ in 0..<120 {
        neighbourhood.wander(0.1,player:startGuide)
        for guide in neighbourhood.guides {
            precondition(length(guide.pos-guide.home)<=7 && !neighbourhood.blocked(guide.pos,0.45))
            precondition(!neighbourhood.traffic.contains{$0.overlaps(guide.pos)})
        }
    }
    precondition(neighbourhood.guides[0].pos==paused)
    let drops=Game()
    drops.testing=true;drops.start()
    let originalSlots=drops.world.crates.count
    drops.time=29;drops.tick(0.1)
    precondition(drops.remainingBoxes.isEmpty)
    drops.time=30;drops.tick(0.01)
    let firstBox=drops.fallingBox!
    drops.pos=drops.world.crates[firstBox]
    precondition(drops.nearbyBox==nil)
    drops.mode = .pause;let progress=drops.dropProgress;drops.tick(60)
    precondition(drops.dropProgress==progress)
    drops.mode = .play;drops.time=38;drops.tick(0.01)
    precondition(drops.nearbyBox==firstBox)
    for drop in 2...20 {
        drops.time=Float(drop*30);drops.updateDrops()
        precondition(drops.remainingBoxes.count==min(drop,3))
        precondition((drops.fallingBox != nil)==(drop<=3))
        precondition(drops.remainingBoxes.contains(firstBox))
    }
    drops.openBox()
    precondition(drops.remainingBoxes.count==2)
    drops.answer="!";drops.finishBox();drops.mode = .play
    drops.time=629;drops.updateDrops()
    precondition(drops.remainingBoxes.count==2 && drops.fallingBox==nil)
    drops.time=630;drops.updateDrops()
    precondition(drops.world.crates.count==originalSlots && drops.fallingBox==firstBox)
    precondition(drops.remainingBoxes.count==3 && drops.fallingBox != nil)
    drops.start()
    precondition(drops.remainingBoxes.isEmpty && drops.fallingBox==nil && drops.nextDrop==30)
    var pace=Pace()
    for second in 0..<120 {
        switch second%60 {
        case 0,34...59:precondition(pace.speed==5)
        case 2,32:precondition(pace.speed==6.5)
        case 4...30:precondition(pace.speed==8)
        default:break
        }
        pace.advance(1)
    }
    let g=Game()
    g.testing=true;g.start()
    do {
        let mover=Game()
        mover.testing=true;mover.start()
        for scoped in [false,true] {
            mover.scoped=scoped
            for (key,arrow) in [("w","up"),("a","left"),("s","down"),("d","right")] {
                func move(_ keys:Set<String>)->P {
                    mover.pos=P(0,6);mover.pace.movingTime=0
                    mover.keys=keys;mover.tick(0.05)
                    return mover.pos
                }
                let expected=move([arrow])
                precondition(expected != P(0,6) && move([key])==expected && move([key,arrow])==expected)
                precondition(mover.cameraPitch==0 && mover.scopePitch==0)
            }
        }
    }
    g.foes=[Zombie(P(0,-14))]
    g.swipe(0,vertical:150)
    precondition(g.scopePitch==0 && g.cameraPitch>0)
    g.aimVertical(100)
    precondition(abs(g.cameraPitch-Float.pi*Tuning.Player.tiltDegrees/180)<0.000001)
    g.aimVertical(-100)
    precondition(abs(g.cameraPitch+Float.pi*Tuning.Player.tiltDegrees/180)<0.000001)
    g.levelView()
    precondition(g.cameraPitch==0)
    g.scoped=true
    g.keys=["i"];g.tick(0.1)
    precondition(g.scopePitch>0 && g.target()==nil)
    g.keys=["k"];g.tick(0.1)
    precondition(abs(g.scopePitch)<0.001 && g.target()==0)
    g.keys=[]
    for gun in [0,5] {
        g.bag.gun=gun
        g.ground=0;g.scopePitch=0
        g.foes=[Zombie(P(0,-4))];g.foes[0].height=4.5
        precondition(g.target()==nil)
        g.swipe(0,vertical:atan(0.45)/(0.006*g.sensitivity))
        precondition(g.target()==0)
        g.ground=4.5;g.foes[0].height=0
        g.aimVertical(-2*atan(0.45)/g.sensitivity)
        precondition(g.target()==0)
        g.aimVertical(-100)
        precondition(g.target()==nil && g.scopePitch > -Float.pi/2)
        g.aimVertical(100)
        precondition(g.target()==nil && g.scopePitch < Float.pi/2)
    }
    g.scoped=false;precondition(g.scopePitch==0)
    g.bag.gun=0
    let firstSeed=g.world.seed
    g.start()
    precondition(g.world.seed != firstSeed)
    g.bag.guns=1 | (1<<2) | (1<<5)
    g.cooldown=0.4
    g.cycleWeapon(1);precondition(g.bag.gun==2)
    g.cycleWeapon(-1);precondition(g.bag.gun==0)
    g.cycleWeapon(-1);precondition(g.bag.usingBat)
    g.cycleWeapon(-1);precondition(g.bag.gun==5)
    g.equip(3);precondition(g.bag.gun==5)
    g.equip(0);precondition(g.bag.gun==0 && g.bag.ammo==10 && g.cooldown==0.4)
    g.jump();g.advancePlayer(.zero,0.1)
    precondition(g.jumpHeight>0)
    let speed=g.verticalSpeed
    g.jump();precondition(g.verticalSpeed==speed)
    for _ in 0..<60 {g.advancePlayer(.zero,0.02)}
    precondition(g.feet==0 && g.verticalSpeed==0)
    for (second,lights) in [(0,[0]),(5,[0,1]),(6,[2]),(12,[1]),(14,[0])] {
        precondition(Game.signalLights(at:Float(second))==lights)
    }
    var initial=[Box](),animated=[Box]()
    g.animatePlaza(into:&initial)
    g.time+=0.22;g.animatePlaza(into:&animated)
    precondition(initial.count==animated.count && initial.count>100 && initial[1].center != animated[1].center)
    for seed:UInt64 in 1...8 {
        g.world=Island(seed:seed)
        precondition(g.world.shore(P(0,1))==224 && g.world.shore(P(0,-1))==224)
        for side:Float in [-1,1] {
            precondition(g.world.landTiles.contains(P(side*192,0)))
            precondition(g.world.landTiles.contains(P(0,side*220)))
        }
        let homes=g.world.buildings.filter{$0.floors==1 && $0.center.y < -88}
        let cityEdge=homes.filter{$0.center.y == -98}
        precondition(cityEdge.count==4 && cityEdge.allSatisfy{$0.front==P(0,1)})
        let cottages=homes.filter{$0.center.y < -98}
        precondition(cottages.count==10)
        for cottage in cottages {
            precondition(cottage.use == .home && cottage.point(P(0,12)).x==0)
            precondition(cottage.center.y>Lighthouse.center.y+20)
            precondition(g.world.landTiles.contains(g.world.tileCenter(cottage.center)))
        }
        let avenueStart=P(0,-88),approach=Lighthouse.center+P(0,10)
        precondition(length(g.walk(avenueStart,approach-avenueStart,0,player:true).0-approach)<0.01)
        for sample in 0..<720 {
            let t=Float(sample)/4
            let whale=g.world.whalePosition(t)
            precondition(length(whale)>g.world.shore(whale)+10)
            precondition(length(whale-P(0,Island.pierEnd))>9)
            for (boat,radius) in g.world.moorings {precondition(length(whale-boat)>radius+8)}
            for i in 0..<2 {
                let duck=Island.duckPosition(t,i)
                precondition(g.world.riverBarrier(duck,pad:0) && abs(duck.y-20)<5)
            }
        }
        precondition(g.world.whalePosition(0)==g.world.whalePosition(180))
        var marine=[Box]()
        g.pos=P(0,Island.pierEnd);g.time=1
        g.drawMarineLife(into:&marine)
        precondition(marine.count>70)
        g.time=0
        let sand=g.world.beaches.max{$0.x<$1.x}!
        let shoreStart=sand+P(1,0)
        let beach=g.world.beaches.first{g.world.beachHeight($0)<0}!
        g.pos=beach
        precondition(abs(g.feet+1)<0.02 && !g.swimming && !g.underground)
        precondition(Zombie(beach).bodyBase(in:g.world,time:0)==g.feet)
        precondition(g.world.blocks.contains{P($0.center.x,$0.center.z)==beach && abs($0.center.y+$0.size.y/2-g.feet)<0.001})
        precondition(g.world.beaches.filter{g.world.inRiver($0,pad:4)}.allSatisfy{g.world.beachHeight($0)==0})
        precondition(g.world.beachHeight(P(16,12))==0)
        let limit=g.walk(shoreStart,P(20,0),0,player:true).0
        precondition(g.world.ocean(limit) && abs(limit.x-sand.x-12)<0.23,"Swimming limit at "+String(describing:limit-sand))
        let mask=g.world.swimMap(),size=Island.swimMapSize
        func lightWater(_ p:P)->Bool {
            mask[(size/2+Int(floor(p.y*2)))*size+size/2+Int(floor(p.x*2))]>0
        }
        precondition(lightWater(limit-P(1,0)) && !lightWater(limit+P(1,0)))
        precondition(lightWater(P(16,20)) && lightWater(P(0,Island.pierEnd+5)))
        precondition(!lightWater(P(0,Island.pierEnd+15)))
        let back=g.walk(limit,shoreStart-limit,0,player:true).0
        precondition(length(back-shoreStart)<0.01 && !g.world.ocean(back))
        precondition(!g.world.canSwimStep(from:P(0,Island.pierEnd-0.1),to:P(0,Island.pierEnd+0.1)))
        let swimmer=g.walk(shoreStart,P(20,0),0,avoidingFurniture:true).0
        precondition(length(swimmer-limit)<0.01)
        precondition(g.world.canSwimStep(from:P(12,13),to:P(12,14)))
        for x:Float in [16,48,-48] {
            let bank=P(x,8),mid=P(x,20)
            g.pos=g.walk(bank,mid-bank,0,player:true).0
            precondition(length(g.pos-mid)<0.001)
            precondition(g.swimming && Zombie(mid).bodyBase(in:g.world,time:0)<0)
            g.pos=g.walk(g.pos,P(0,12),0,player:true).0
            precondition(!g.swimming && abs(g.pos.y-32)<0.01)
            let chase=g.walk(bank,g.pos-bank,0,avoidingFurniture:true).0
            precondition(length(chase-g.pos)<0.01)
        }
        precondition(!g.world.canSwimStep(from:P(319.9,20),to:P(320,20)))
        g.pos=P(16,20)
        let hunter=Zombie(P(16,12))
        precondition(g.pursuit(hunter)==g.pos)
        precondition(g.world.bridgeTarget(from:P(6,20),to:P(0,20),fromHeight:0,toHeight:Island.bridgeRise)==P(6,31))
        let hulls=g.world.blocks.filter{$0.center.y == -0.62 || $0.center.y == -0.58 || $0.center.y == -0.63}
        precondition(hulls.count==12)
        for block in hulls {
            let point=P(block.center.x,block.center.z)
            let radius:Float=block.center.y == -0.63 ? 11.5:block.center.y == -0.62 ? 3.3:3.7
            precondition(g.world.landTiles.allSatisfy{g.world.tileDistance(point,$0)>=20+radius})
        }
        precondition(g.world.crates.count==16 && !g.world.blocked(P(0,6),0.5))
        for p in g.world.crates {precondition(!g.world.blocked(p,0.5) && g.world.house(p)==nil)}
        print("Wildlife",seed,g.world.birdRoutes.count,g.world.bearTrails.count);precondition(g.world.birdRoutes.count>=3)
        for route in g.world.birdRoutes {precondition(length(route.end-route.start)>9)}
        precondition(g.world.bearTrails.count==2)
        precondition(length(g.world.bearTrails[0].0-g.world.bearTrails[1].0)>60)
        for (a,b) in g.world.bearTrails {
            for i in 0...16 {
                let point=a+(b-a)*(Float(i)/16)
                precondition(!g.world.blocked(point,0.8) && !g.world.nearStreet(point,9))
            }
        }
        var wildlife=[Box](),later=[Box]()
        let savedTime=g.time
        g.time=0;g.drawWildlife(into:&wildlife)
        g.time=1;g.drawWildlife(into:&later)
        g.time=savedTime
        precondition(wildlife.count==later.count && wildlife.count>60)
        precondition(wildlife[0].center != later[0].center && wildlife[42].center != later[42].center)
        // The central avenue stays clear between the traffic lanes.
        precondition(length(g.walk(P(0,6),P(0,-88),0).0-P(0,-82))<0.01)
        precondition(!g.world.blocked(P(2.05,-24.3),0.45))
        precondition(g.world.traffic.filter{$0.kind == .car}.count==12)
        precondition(g.world.traffic.filter{$0.kind == .bike}.count==2)
        for kind in [CityCar.Kind.lorry,.forklift] {
            precondition(g.world.traffic.filter{$0.kind==kind}.count==1)
        }
        for var vehicle in g.world.traffic where vehicle.kind != .car {
            for i in 0..<400 {
                let t=vehicle.lap*Float(i)/400
                let (p,axis)=vehicle.pose(t)
                precondition(!g.world.blocked(p,vehicle.body.y),"Blocked route at \(p)")
                precondition(dot(vehicle.pose(t+0.1).0-p,axis)>0)
            }
            let (p,axis)=vehicle.pose(vehicle.distance)
            let before=vehicle.distance
            vehicle.advance(0.1,player:p+axis*(vehicle.body.x+0.8),feet:0)
            precondition(vehicle.distance==before)
            vehicle.advance(0.1,player:.zero,feet:0)
            precondition(vehicle.distance != before)
        }
        var car=g.world.traffic[0]
        let start=car.pose(car.distance).0
        car.advance(0.1,player:.zero,feet:0)
        precondition(length(car.pose(car.distance).0-start)>0.29)
        let chair=g.world.furniture[1],axis=chair.room.front
        g.world.bumpFurniture(chair.position-axis*0.8,from:chair.position-axis)
        precondition(g.world.furniture[1].offset.y>chair.offset.y && g.world.furniture[1].fall != .zero)
        // Push the table sideways until pinned, then keep walking into its edge.
        let saved=g.world.furniture
        let table=saved[0],side=table.room.across
        let stoppedAt=g.walk(table.position+side*(table.half.x+0.6),-side*4,0,player:true).0
        let pushed=g.world.furniture[0]
        precondition(pushed.offset.x<table.offset.x)
        precondition(dot(stoppedAt-pushed.position,side)>=table.half.x+0.449)
        precondition(g.walk(stoppedAt,side*0.2,0,player:true).0 != stoppedAt)
        g.world.furniture=saved
        precondition(Island.bridgeX==[-168,0,168])
        for x in -180...180 {
            let p=P(Float(x),20)
            let deck=Island.bridgeX.contains{abs(Float(x)-$0)<=2}
            precondition(g.world.blocked(p,0.45) != deck)
        }
        for x in Island.bridgeX {
            for side:Float in [-1,1] {
                let approach=Island.bridgeHalfSpan(x)+2
                let start=P(x,20+side*approach),finish=P(x,20-side*approach)
                var point=start,level:Float=0
                for _ in 0..<Int(approach*8) {
                    let next=g.walk(point,P(0,-side*0.25),level,player:true)
                    precondition(abs(next.1-level)<0.11 && !g.world.water(next.0,height:next.1))
                    (point,level)=next
                }
                precondition(length(point-finish)<0.01 && level==0)
                let inland=P(x,start.y-side*4)
                precondition(!g.world.inRiver(inland) && g.world.onBridge(inland))
                precondition(Island.deckHeight(x,inland.y)>0)
                if x != 0 {
                    let bend=P(x<0 ? -156:156,start.y)
                    precondition(length(g.walk(bend,start-bend,0,player:true).0-start)<0.01)
                }
                let middle=P(x,20)
                let top=g.walk(start,middle-start,0,player:true)
                precondition(abs(top.1-Island.bridgeRise)<0.01 && !g.world.water(middle,height:top.1))
                precondition(abs(g.walk(middle,P(6,0),top.1,player:true).0.x-x)<2.7)
                let dive=middle+P(6*side,0)
                let over=g.walk(dive,P(-12*side,0),0,6,player:true)
                precondition(length(over.0-(middle-P(6*side,0)))<0.01 && over.1==0)
                g.pos=dive;g.ground=0;g.jumpHeight=6;g.verticalSpeed = -2;g.parachute=true
                for _ in 0..<40 {g.advancePlayer((middle-dive)/40,0.005)}
                precondition(length(g.pos-middle)<0.01 && g.ground==top.1 && abs(g.feet-5.4)<0.1)
                for _ in 0..<60 {g.advancePlayer(.zero,0.02)}
                precondition(g.feet==top.1 && !g.parachute && !g.swimming)
                g.jumpHeight=1.5
                g.advancePlayer(dive-middle,0.02)
                precondition(length(g.pos-dive)<0.01 && abs(g.feet-top.1-1.5)<0.05)
                g.pos=dive;g.ground=0;g.jumpHeight=0;g.verticalSpeed=0;g.waterMotion=nil;g.parachute=false
                g.yaw=side>0 ? -.pi/2:.pi/2
                for _ in 0..<60 {g.advancePlayer(P(-side*0.1,0),0.02)}
                precondition(length(g.pos-middle)<0.01 && g.swimming && !g.climbingOut)
                precondition(Zombie(middle).bodyBase(in:g.world,time:0)<0)
                precondition(g.cameraDistance()>2)
                let bank=g.walk(middle,P(0,side*12),0,player:true)
                precondition(abs(bank.0.y-20)<=Island.channelHalfWidth(x)+0.01 && bank.1==0)
                for _ in 0..<60 {g.advancePlayer(P(-side*0.1,0),0.02)}
                precondition(g.swimming && length(g.pos-(middle-P(6*side,0)))<0.01)
                var swimmer=Zombie(dive)
                for _ in 0..<80 {
                    let delta=g.pursuit(swimmer)-swimmer.pos
                    (swimmer.pos,swimmer.height)=g.walk(swimmer.pos,delta/max(1,length(delta)/0.2),swimmer.height,avoidingFurniture:true)
                }
                precondition(length(swimmer.pos-g.pos)<0.3 && swimmer.height==0)
                var z=Zombie(start+P(6,0))
                g.pos=finish+P(6,0)
                for _ in 0..<260 {
                    let d=g.pursuit(z)-z.pos
                    z.pos=g.walk(z.pos,d/max(1,length(d)/0.2),0,avoidingFurniture:true).0
                }
                precondition(length(z.pos-g.pos)<0.3,"Bridge pursuit failed at \(z.pos)")
            }
        }
        var connected:Set<P>=[.zero],queue=[P.zero]
        while let tile=queue.popLast() {
            for offset in [P(4,0),P(-4,0),P(0,4),P(0,-4)] {
                let q=tile+offset
                if g.world.streets.contains(q) && !connected.contains(q) && !g.world.blocked(q,0.45) {
                    connected.insert(q);queue.append(q)
                }
            }
        }
        for approach in [P(-28,0),P(28,0),P(0,-36),P(0,36)] {
            let gate=Stadium.center+approach
            precondition(connected.contains(gate))
            let inside=g.walk(gate,-approach,0,player:true).0
            precondition(length(inside-Stadium.center)<0.02)
            precondition(length(g.walk(inside,approach,0,player:true).0-gate)<0.02)
        }
        for end:Float in [-20,20] {
            for x:Float in [-2.2,2.2] {
                precondition(g.world.blocked(Stadium.center+P(x,end),0.45))
            }
        }
        precondition(g.world.buildings.filter{$0.use == .church}.count==1)
        let church=g.world.buildings.first{$0.use == .church}!
        precondition(church.center==g.world.churchCenter && church.front==P(1,0))
        let crossing=church.center+Church.crossing
        let bell=g.world.blocks.first{$0.size.w==Float(0xe7a930) && $0.center.y==10.83}!
        precondition(P(bell.center.x,bell.center.z)==crossing)
        precondition(!g.world.blocked(crossing,0.45))
        precondition(!g.world.walls.contains{g.world.inChurchyard($0.0)})
        precondition(!g.world.crates.contains(where:g.world.inChurchyard))
        precondition(!g.world.buildings.contains{$0.use != .church && g.world.inChurchyard($0.center)})
        let lamps=g.world.blocks.filter{$0.style.y==9}
        precondition(lamps.count==40)
        for lamp in lamps {
            let inward=Stadium.center-P(lamp.center.x,lamp.center.z)
            precondition(lamp.style.z>0 && dot(normalize(inward),P(-sin(lamp.center.w),cos(lamp.center.w)))>0.95)
        }
        for stand in Stadium.stands {
            precondition(g.world.blocked(Stadium.center+stand.offset,0.45))
        }
        for sign:Float in [-1,1] {
            for (start,direction) in [(P(16,10),P(1,0)),(P(10,24),P(0,1)),(P(16,24),normalize(P(1,1)))] {
                let edge=Stadium.center+start*sign
                let step=direction*sign
                if seed==1 {
                    let camera=Game()
                    camera.world=g.world
                    camera.yaw=atan2(step.x,-step.y)
                    var previous:Float=0
                    for i in -10...74 {
                        camera.pos=edge+step*(Float(i)*0.08)
                        camera.ground=Stadium.terrace(camera.pos)
                        let height=camera.feet+camera.cameraStepOffset
                        precondition(abs(height-previous)<0.064 && camera.cameraDistance()==4.8)
                        previous=height
                    }
                }
                var point=edge-step*0.6,level:Float=0
                for row in 1...5 {
                    (point,level)=g.walk(point,step*1.2,level,player:true)
                    precondition(abs(level-Float(row)*Stadium.rowRise)<0.001)
                }
                var z=edge-step*0.6,h:Float=0
                for row in 1...5 {
                    (z,h)=g.walk(z,step*1.2,h,avoidingFurniture:true)
                    precondition(abs(h-Float(row)*Stadium.rowRise)<0.001)
                }
                (z,h)=g.walk(z,-step*6,h,avoidingFurniture:true)
                precondition(h==0 && length(z-edge+step*0.6)<0.01)
                let down=g.walk(point,-step*6,level,player:true)
                precondition(down.1==0 && length(down.0-edge+step*0.6)<0.01)
            }
        }
        if seed==1 {
            for side:Float in [-1,1] {
                for (offset,along,outward) in [(P(21*side,0),P(0,1),P(side,0)),(P(0,29*side),P(1,0),P(0,side))] {
                    let walker=Game()
                    walker.mode = .play
                    for shift:Float in [-0.19,0.4,0.99] {
                        let middle=Stadium.center+offset+outward*shift
                        walker.pos=middle-along*4
                        walker.ground=Stadium.terrace(walker.pos)
                        for direction:Float in [1,-1] {
                            for _ in 1...80 {
                                walker.advancePlayer(along*(0.1*direction),1/60)
                                precondition(walker.jumpHeight==0 && walker.ground==5*Stadium.rowRise)
                            }
                            precondition(length(walker.pos-middle-along*(4*direction))<0.01)
                        }
                    }
                    let top=walker.ground
                    walker.advancePlayer(outward*1.1,1/60)
                    precondition(walker.ground==0 && walker.jumpHeight>top-0.1 && walker.jumpHeight<top)
                }
            }
        }
        let fan=Game()
        fan.mode = .play
        fan.pos=Stadium.center+P(15.8,10)
        fan.jump()
        for _ in 0..<60 {fan.advancePlayer(P(0.02,0),1/60)}
        precondition(fan.ground==Stadium.rowRise && fan.jumpHeight==0)
        precondition(g.walk(Stadium.center+P(23,10),P(-2,0),0,player:true).0.x>=Stadium.center.x+22)
        if seed==1 {
            let chase=Game()
            chase.testing=true;chase.start(seed:seed)
            let outside=Stadium.center+P(23,10)
            precondition(chase.walk(outside,P(-2,0),0,avoidingFurniture:true).0.x>=Stadium.center.x+22)
            let mast=Stadium.center+Stadium.mastOffset
            precondition(!chase.world.meleeClear(mast-P(0.6,0),mast+P(0.6,0),5*Stadium.rowRise))
            chase.pos=Stadium.center+P(21.95,10)
            chase.ground=Stadium.terrace(chase.pos)
            chase.foes=[Zombie(outside)]
            chase.spawn=1000;chase.time=160;chase.hurt=100
            for _ in 0..<400 {chase.tick(0.05)}
            precondition(chase.foes[0].height==chase.ground && length(chase.pos-chase.foes[0].pos)<1.1)
            chase.hurt=0;chase.tick(0.05)
            precondition(chase.hp==Tuning.Player.startingHP-Tuning.Enemies.damage)
            chase.pos=Stadium.center+P(12,10);chase.ground=0;chase.hurt=100
            for _ in 0..<120 {chase.tick(0.05)}
            precondition(chase.foes[0].height==0 && length(chase.pos-chase.foes[0].pos)<1.1)
            print("Passed stadium gate pursuit, terrace climbing, attack and descent")
        }
        let pond=g.world.mansionCenter+P(27,0)
        precondition(g.world.blocks.contains{P($0.center.x,$0.center.z)==pond && $0.size.w==0x35baca})
        precondition(g.world.crates.allSatisfy{!g.world.inGarden($0)})
        for side:Float in [-1,1] {
            let path=pond+P(0,side*4)
            precondition(length(g.walk(path,P(0,side*14),0).0-path-P(0,side*14))<0.02)
        }
        let city=g.world.buildings.filter{$0.roofAccessible}
        precondition(city.count==48)
        precondition(g.world.buildings.filter{$0.use == .warehouse}.count==6)
        precondition(g.world.docks.count==2)
        for dock in g.world.docks {
            let tip=dock-P(17,0)
            precondition(!g.world.water(tip) && g.world.ocean(tip-P(2,0)))
            precondition(length(g.walk(dock,tip-dock,0,player:true).0-tip)<0.01)
        }
        for village in g.world.villages {
            let lots=g.world.buildings.filter{$0.floors==1 && abs($0.center.x-village.x)<=16 && abs($0.center.y-village.y)<=30}
            precondition(lots.filter{$0.use == .home}.count==6 && lots.filter{$0.use == .shop}.count==2)
            precondition(lots.count==8)
            for home in lots where home.use == .home {
                let path=home.point(P(0,7.5))
                precondition(g.world.inGarden(path) && !g.world.blocked(path,0.5))
            }
        }
        for start in stride(from:0,to:city.count,by:4) {
            let block=city[start..<start+4]
            precondition(block.filter{$0.office}.count==3)
            precondition(Set(block.map{$0.front}).count==4)
            let center=block.reduce(P.zero){$0+$1.center}/4
            precondition(!g.world.streets.contains(center))
        }
        for b in g.world.buildings {
            if b.use == .warehouse {
                precondition(!b.roofAccessible && b.halfDepth==16 && b.doorEnds.count==2)
                for end in b.doorEnds {
                    let street=b.point(P(0,20*end)),opposite=b.point(P(0,-20*end))
                    precondition(connected.contains(street))
                    precondition(length(g.walk(street,opposite-street,0,player:true).0-opposite)<0.02)
                    precondition(g.world.blocked(b.point(P(3,16*end)),0.45))
                    precondition(g.world.blocked(b.point(P(6,12*end)),0.45))
                }
                continue
            }
            let setback:Float=b.use == .mansion ? 24:b.roofAccessible ? 20-Island.towerOffset:b.front.x != 0 ? 12:10
            let street=b.point(P(0,setback))
            let tile=P(round(street.x/4),round(street.y/4))*4
            if b.roofAccessible {
                for other in g.world.buildings where other.roofAccessible && other.center != b.center {
                    let delta=simd_abs(b.center-other.center)
                    precondition(max(delta.x,delta.y)-b.halfWidth-other.halfWidth>=3)
                }
                for side in [P(0,1),P(0,-1),P(1,0),P(-1,0)] {
                    precondition(!g.world.nearStreet(b.center+side*b.halfWidth,setback-0.01-b.halfWidth))
                }
            }
            precondition(connected.contains(tile),"Disconnected door at \(street) seed \(seed)")
            precondition(length(g.walk(street,(4-setback)*b.front,0).0-b.point(P(0,4)))<0.01)
        }
        precondition(g.world.guides.count==7)
        for (i,guide) in g.world.guides.enumerated() {
            let p=guide.pos
            precondition(!g.world.blocked(p,0.7) && g.world.house(p)==nil)
            precondition(g.world.crates.allSatisfy{length(p-$0)>3})
            precondition(g.world.guides.prefix(i).allSatisfy{length(p-$0.pos)>25})
            // Follow the main road and turn onto each guide's street.
            let roadY=i==2 ? p.y-2.4:p.y
            var origin=P(0,6)
            for target in [P(0,roadY),P(p.x,roadY),p] {
                let end=g.walk(origin,target-origin,0).0
                origin=end
                precondition(length(end-target)<0.02,"Guide route blocked at \(end) heading for \(p)")
            }
        }
        precondition(g.world.relics.count==8)
        for (p,kind) in g.world.relics {
            precondition(g.world.crates.allSatisfy{length(p-$0)>=7})
            if kind == .arch {
                precondition(g.world.clear(p-P(0,3),p+P(0,3),0))
                precondition(!g.world.blocked(p,0.45))
            } else {precondition(g.world.blocked(p,0.45))}
        }
        precondition(!g.world.lines.isEmpty)
        for trip in g.world.lines {
            precondition(trip.from>trip.to)
            g.ground=trip.from
            let startYaw=g.yaw
            let origin=trip.start+P(0,0.75)
            g.pos=origin
            g.useTraversal()
            precondition(g.ride != nil && g.pos==origin && g.yaw==startYaw)
            g.advancePlayer(.zero,ZipLine.boarding/2)
            precondition(abs(g.yaw-startYaw-g.boardingTurn/2)<0.001)
            precondition(length(g.pos-(origin+trip.start)/2)<0.001)
            for _ in 0..<200 where g.ride != nil {
                g.advancePlayer(P(0,1),0.02)
                precondition(!g.parachute)
            }
            precondition(dot(g.forward,normalize(trip.end-trip.start))>0.999)
            precondition(g.ride==nil && g.pos==trip.end && g.feet==trip.to)
            precondition(g.nearbyLine==nil)
            g.useTraversal()
            precondition(g.ride==nil)
        }
        let launch=g.world.buildings[0]
        g.pos=launch.point(P(0,-5));g.ground=launch.roof
        g.jump()
        for _ in 0..<30 {g.advancePlayer(launch.vector(P(0,-0.1)),0.02)}
        precondition(g.parachute && g.verticalSpeed >= -3)
        for _ in 0..<550 {g.advancePlayer(.zero,0.02)}
        precondition(g.feet==0 && !g.parachute)
        for home in g.world.buildings where home.use != .warehouse {
            let p=home.center
            g.pos=home.point(P(0,home.halfDepth+1));g.ground=0
            func go(_ x:Float,_ z:Float){
                let target=home.point(P(x,z))
                g.advancePlayer(target-g.pos,0.02)
                precondition(length(g.pos-target)<0.02,"Blocked at \(g.pos) heading to \(target) at \(g.ground) lift \(g.jumpHeight) in \(p) seed \(seed)")
            }
            go(0,4)
            if home.use == .mansion {
                precondition(home.storeyHeight>Building.rise)
                precondition(home.floors==2 && !home.roofAccessible)
                precondition(home.surface(p,below:100)==home.storeyHeight)
                precondition(home.surface(home.point(P(4,2.9)),below:home.storeyHeight+0.32)<0.11)
                go(0,-2);go(4,-2)
                precondition(g.ground==0 && home.routeLevel(P(4,-2),0)==0)
                precondition(g.walk(g.pos,home.vector(P(0,2)),0).0 != home.point(P(4,0)))
                go(4,-4);go(0,-4);go(0,4)
                for level:Float in [0,home.storeyHeight] {
                    if level>0 {go(4,4);go(4,-4);go(0,-4)}
                    precondition(g.ground==level)
                    for z:Float in [-4,4] {
                        go(0,z)
                        for x:Float in [-9,9] {go(x,z);go(0,z)}
                        precondition(home.solid(home.point(P(6,0)),0.45,level))
                    }
                }
                go(0,-10);go(3,-10);go(0,-10)
                precondition(g.ground==home.storeyHeight)
                let outward=home.vector(P(0,-1))
                let stop=g.walk(g.pos,outward*4,g.ground)
                precondition(stop.1==home.storeyHeight && home.local(stop.0).y > -12)
                go(0,-4);go(4,-4);go(4,4);go(0,4);go(0,10)
                precondition(g.ground==0)
                go(0,4);go(4,4);go(4,-4);go(0,-4);go(0,-11)
                g.jump()
                for _ in 0..<30 {g.advancePlayer(outward*0.1,0.02)}
                precondition(g.ground==0 && g.feet>home.storeyHeight && home.local(g.pos).y < -13)
                for _ in 0..<150 {g.advancePlayer(.zero,0.02)}
                precondition(g.feet==0 && !g.parachute)
                go(0,-9)
                precondition(home.solid(home.point(P(0,-8)),0.45,0))
                precondition(g.ground==0)
                continue
            }
            if home.use == .church {
                go(0,-8);go(0,-2);go(8,-2);go(0,-2)
                go(-11,-2);go(0,-2);go(0,12)
                precondition(!home.contains(home.center+P(6,7)))
                precondition(g.world.blocked(home.center+P(-2,-9),0.45))
                precondition(g.world.blocked(home.center+P(1,9),0.45))
                let south=home.center+Church.south+P(0,2)
                g.pos=home.center+P(0,0)
                var visitor=Zombie(south)
                for _ in 0..<90 {
                    let delta=g.pursuit(visitor)-visitor.pos
                    visitor.pos=g.walk(visitor.pos,delta/max(1,length(delta)/0.18),0,avoidingFurniture:true).0
                }
                precondition(length(visitor.pos-g.pos)<0.3)
                precondition(!home.roofAccessible)
                continue
            }
            if home.floors==1 {
                go(4,4);go(4,0);go(4,-4)
                precondition(g.ground==0 && !home.stair(P(4,0)))
                go(4,4);go(0,4);go(0,7)
                let drop=g.walk(home.point(P(0,8)),home.vector(P(0,-8)),0,10,player:true)
                precondition(!home.contains(drop.0) && drop.1==0)
                continue
            }
            if home.office {
                let savedTime=g.time
                precondition(home.halfWidth==7 && home.halfDepth==7 && !home.stair(P(4,0)))
                for lane in OfficeLift.lanes {
                    g.time=(lane>0 ? 0:Float(home.floors)*OfficeLift.stopTime)+OfficeLift.slideTime
                    go(0,lane);go(4,lane)
                    for leg in 0..<(2*home.floors) {
                        let level=Float(min(leg,2*home.floors-leg))*Building.rise
                        let car=OfficeLift(home,g.time,lane),other=OfficeLift(home,g.time,-lane)
                        precondition(g.ground==level && car.open(at:level))
                        precondition(car.up != other.up && car.height+other.height==home.roof)
                        go(0,lane);go(4,lane)
                        g.time+=OfficeLift.dwell-OfficeLift.slideTime+OfficeLift.travel/2
                        g.carryLiftPassengers()
                        precondition(abs(abs(g.ground-level)-Building.rise/2)<0.001)
                        precondition(g.ground+OfficeLift(home,g.time,-lane).height==home.roof)
                        let locked=g.walk(g.pos,home.vector(P(-4,0)),g.ground,player:true)
                        precondition(home.inLift(home.local(locked.0)) && locked.1==g.ground)
                        let divider=g.walk(g.pos,home.vector(P(0,-2*lane)),g.ground,player:true)
                        precondition(home.local(divider.0).y*lane>0)
                        let empty=g.walk(home.point(P(0,lane)),home.vector(P(4,0)),level,player:true)
                        precondition(!home.inLift(home.local(empty.0)) && empty.1==level)
                        g.time+=OfficeLift.travel/2+OfficeLift.slideTime
                        g.carryLiftPassengers()
                    }
                    precondition(g.ground==0)
                    go(0,lane);go(0,home.halfDepth+1)
                }
                g.time=savedTime
                continue
            }
            for floor in 1...home.floors {
                go(4,4);go(4,-4)
                precondition(g.ground==Float(floor)*Building.rise)
                go(0,-4)
                if floor<home.floors {go(0,4)}
            }
            for floor in (0..<home.floors).reversed() {
                go(4,-4);go(4,4)
                precondition(g.ground==Float(floor)*Building.rise)
                go(0,4)
                if floor>0 {go(0,-4)}
            }
            go(0,7)
        }
    }
    for guide in g.world.guides {
        g.pos=guide.pos
        precondition(!g.world.blocked(g.pos,0.45))
        precondition(g.nearbyGuide?.tip==guide.tip)
    }
    let tower=g.world.buildings.first{!$0.office && $0.floors>1}!
    for room in g.world.buildings {
        for floor in 0..<room.floors {
            let indices=room.items(at:Float(floor)*room.storeyHeight)
            let kinds=indices.map{g.world.furniture[$0].kind}
            precondition(kinds.contains(.desk)==room.office && kinds.contains(.bed)==(room.use == .home || (room.use == .mansion && floor==1)))
            precondition(!room.office || room.floors>1)
            if room.use == .mansion {
                precondition(kinds.filter{$0 == .bed}.count==(floor==1 ? 4:0))
                precondition(kinds.contains(.kitchen)==(floor==0))
            }
            precondition(indices.count==(room.use == .mansion ? 12:6) && indices.allSatisfy{g.world.furniture[$0].room.center==room.center})
        }
        precondition(room.items(at:room.roof).isEmpty)
    }
    for tower in [tower,g.world.buildings.first{$0.office}!] {
        let lower=tower.furnitureStart+1
        let upper=Building.rise,lowerChair=g.world.furniture[lower].offset
        let i=tower.items(at:upper).lowerBound+1
        let chair=g.world.furniture[i],axis=tower.front
        g.world.bumpFurniture(chair.position-axis*0.8,from:chair.position-axis,height:upper)
        precondition(g.world.furniture[i].offset != chair.offset && g.world.furniture[lower].offset==lowerChair)
        let moved=g.world.furniture[i].position
        precondition(g.world.furnitureBlocks(tower,moved-axis,moved+axis,upper))
        let start=tower.point(P(-5,0)),goal=tower.center
        let stopped=g.walk(start,goal-start,upper,avoidingFurniture:true)
        precondition(tower.local(stopped.0).x < -4.2)
        var point=start
        for _ in 0..<180 where length(point-goal)>0.15 {
            let target=g.world.route(tower,tower.local(point),.zero,upper)
            let delta=target-point
            point=g.walk(point,delta/max(1,length(delta)/0.12),upper,avoidingFurniture:true).0
            precondition(!g.world.furnitureBlocks(tower,point,point,upper))
        }
        precondition(length(point-goal)<0.2,"Furniture detour failed at "+String(describing:tower.local(point)))
        print("Passed furnished floor, chair movement and zombie detour checks")
    }
    do {
        let office=g.world.buildings.first{$0.office}!
        // Panels remain in the scene throughout the cycle, including at full travel.
        for lane in OfficeLift.lanes {
            let level:Float=lane>0 ? 0:office.roof
            for phase:Float in [0,0.125,0.25,0.375,0.5] {
                let opening=OfficeLift(office,phase,lane)
                let closing=OfficeLift(office,OfficeLift.dwell-phase,lane)
                let gap=opening.gap(at:level)
                precondition(gap==closing.gap(at:level))
                let threshold=P(OfficeLift.entry,lane)
                for t in [phase,OfficeLift.dwell-phase] {
                    let step=office.liftStep(from:threshold-P(0.1,0),to:threshold,level:level,time:t)
                    precondition((step != nil)==(gap>0.45))
                    let edge=threshold+P(0,0.8)
                    precondition(office.liftStep(from:edge-P(0.1,0),to:edge,level:level,time:t)==nil)
                }
                precondition(opening.open(at:level)==(gap>0.45))
                precondition(!opening.open(at:level,offset:0.8))
                var panels=[Box]()
                office.drawLift(at:phase,into:&panels)
                let doors=panels.filter{abs($0.center.y-level-1.48)<0.001 && abs($0.size.y-2.86)<0.001}
                precondition(doors.count==16)
                let platform=panels.first{abs($0.size.y-0.26)<0.001}!
                let front=office.local(P(platform.center.x,platform.center.z)).x-platform.size.x/2
                for (i,a) in doors.enumerated() {
                    let p=office.local(P(a.center.x,a.center.z))
                    precondition(p.x+a.size.x/2<front)
                    for b in doors.dropFirst(i+1) {
                        let delta=p-office.local(P(b.center.x,b.center.z))
                        let extent=(a.size+b.size)/2
                        precondition(abs(delta.x)+0.001>=extent.x || abs(delta.y)+0.001>=extent.z)
                    }
                }
                let edges=doors.filter{$0.size.w==Float(0x34495e)}
                precondition(edges.count==4)
                for panel in edges {
                    let z=office.local(P(panel.center.x,panel.center.z)).y
                    if OfficeLift.lane(z)==lane {precondition(abs(abs(z-lane)-0.035-gap)<0.001)}
                }
            }
        }
        let rider=Game()
        rider.testing=true;rider.start();rider.world=g.world;rider.spawn=999
        // Try long moves in every building orientation, on both sides of
        // the landing gate, and across the headhouse above the parapet.
        var fronts=Set<P>()
        for room in rider.world.buildings where room.office && fronts.insert(room.front).inserted {
            for lane in OfficeLift.lanes {
                let lobby=P(1.5,lane),car=P(4.5,lane)
                func move(_ from:P,_ to:P,_ floor:Float,_ jump:Float=0)->P {
                    let step=rider.walk(room.point(from),room.vector(to-from),floor,jump,player:true)
                    precondition(step.1==floor)
                    return room.local(step.0)
                }
                rider.time=lane>0 ? OfficeLift.slideTime:Float(room.floors)*OfficeLift.stopTime+OfficeLift.slideTime
                precondition(length(move(lobby,car,0)-car)<0.01)
                precondition(length(move(car,lobby,0)-lobby)<0.01)
                precondition(move(car,P(8,lane),0).x<6)
                precondition(move(car,P(4.5,-lane),0).y*lane>0)
                precondition(abs(move(car,P(4.5,5*lane),0).y)<3)
                precondition(move(lobby,car,0,1.4).x<OfficeLift.entry)
                let closed=move(lobby,car,Building.rise)
                precondition(closed.x<=OfficeLift.entry-0.65)
                rider.time-=OfficeLift.slideTime
                precondition(move(car,lobby,0).x>=OfficeLift.entry+0.58)
                let over=room.roof+1
                precondition(move(lobby,P(6,lane),0,over).x<OfficeLift.entry)
                precondition(move(P(7.6,lane),car,0,over).x>=7)
                precondition(length(move(lobby,car,0,room.roof+5)-car)<0.01)
            }
        }
        precondition(fronts.count==4)
        rider.pos=office.point(P(4,0))
        rider.parachute=true;rider.verticalSpeed = -3;rider.jumpHeight=office.roof+4.3
        rider.advancePlayer(.zero,0.04)
        precondition(!office.overlapsLiftHousing(rider.pos,feet:rider.feet))
        for _ in 0..<40 {rider.advancePlayer(.zero,0.04)}
        precondition(rider.ground==office.liftRoof && !rider.parachute)
        rider.carryLiftPassengers()
        precondition(rider.ground==office.liftRoof)
        var climber=Zombie(office.center)
        climber.height=office.roof
        for _ in 0..<80 {
            if !rider.advanceClimb(&climber,0.15) {break}
        }
        precondition(climber.height==office.liftRoof && office.overLift(climber.pos))
        rider.advancePlayer(office.center-rider.pos,0.04)
        precondition(rider.ground==office.roof && rider.jumpHeight>4)
        for _ in 0..<45 {rider.advancePlayer(.zero,0.04)}
        precondition(rider.ground==office.roof && rider.jumpHeight==0)
        rider.bag.powerUps.insert(.highJump)
        rider.jump()
        for _ in 0..<14 {rider.advancePlayer(.zero,0.04)}
        precondition(rider.feet>office.liftRoof)
        rider.advancePlayer(office.point(P(4,0))-rider.pos,0.04)
        precondition(office.overLift(rider.pos))
        for _ in 0..<45 {rider.advancePlayer(.zero,0.04)}
        precondition(rider.ground==office.liftRoof)
        rider.ground=0
        print("Passed elevator walls, doors, dividers and overhead clearance checks")
        rider.pos=office.point(P(4,OfficeLift.halfDepth));rider.time=OfficeLift.dwell
        for _ in 0..<20 {rider.tick(0.05)}
        precondition(abs(rider.ground-Building.rise/2)<0.01)
        precondition(!rider.clearShot(to:office.center,height:1.2))
        rider.mode = .pause
        let paused=rider.ground
        rider.tick(3)
        precondition(rider.ground==paused)
        rider.mode = .play
        for _ in 0..<31 {rider.tick(0.05)}
        precondition(rider.ground==Building.rise)
        precondition(rider.clearShot(to:office.center,height:Building.rise+1.2))
        g.time=0;g.pos=office.center;g.ground=Building.rise
        g.foes=[Zombie(office.point(P(0,4)))]
        for _ in 0..<170 {
            g.time+=0.05
            g.carryLiftPassengers()
            let path=g.pursuit(g.foes[0])-g.foes[0].pos
            g.moveZombie(0,by:path/max(1,length(path)/0.19))
        }
        precondition(length(g.foes[0].pos-g.pos)<0.4 && g.foes[0].height==g.ground)
        g.foes=[]
        print("Passed automatic office lift cycles, gates and zombie boarding")
    }
    // Drift over the stair opening, then walk back up to the roof.
    for x:Float in [4,5.95] {
        g.pos=tower.point(P(x,-3.1))
        g.ground=0;g.jumpHeight=tower.roof+1;g.verticalSpeed = -3
        for _ in 0..<7 {g.advancePlayer(tower.vector(P(0,0.1)),0.02)}
        precondition(!g.parachute && g.jumpHeight==0)
        precondition(abs(g.ground-(tower.roof-0.45))<0.001)
        g.advancePlayer(tower.vector(P(0,-1)),0.02)
        precondition(g.ground==tower.roof && tower.local(g.pos).y < -3)
    }
    var camera=CameraFollow()
    precondition(camera.update(limit:0,dt:0.016)==0)
    let first=camera.update(limit:4.8,dt:0.016)
    precondition(first>0 && first<1)
    precondition(camera.update(limit:0.2,dt:0.016)==0.2)
    for direction:Float in [-1,1] {
        g.pos=tower.point(P(4,-3*direction))
        g.ground=direction<0 ? 0:Building.rise
        for _ in 0..<90 {
            let before=g.scopeEye
            g.advancePlayer(tower.vector(P(0,direction/15)),1/60)
            precondition(abs(abs(g.scopeEye-before)-0.05)<0.001,"Uneven stair movement")
        }
    }
    g.pos=tower.center;g.ground=tower.roof
    for side in [P(8,0),P(-8,0),P(0,8),P(0,-8)] {
        var climber=Zombie(tower.center+side)
        for _ in 0..<500 {
            if !g.advanceClimb(&climber,0.1) {break}
            if climber.climb != nil {
                let yaw=climber.facing(tower.center+side*2)
                precondition(dot(P(sin(yaw),-cos(yaw)),normalize(side)) < -0.999)
            }
        }
        precondition(climber.climb==nil && climber.height==tower.roof)
        precondition(!tower.solid(climber.pos,0.45,climber.height))
        precondition(!tower.stair(tower.local(climber.pos)))
    }
    // Run a full pursuit at both normal and late-game movement speeds.
    for stride:Float in [0.075,0.32] {
        var walker=Zombie(tower.point(P(0,7)))
        func chase(_ local:P,_ floor:Float,_ label:String){
            g.pos=tower.point(local);g.ground=floor
            for _ in 0..<Int(210/stride) {
                if length(walker.pos-g.pos)<0.9 && abs(walker.height-floor)<0.4 {return}
                let delta=g.pursuit(walker)-walker.pos
                let step=delta/max(stride,length(delta))*stride
                (walker.pos,walker.height)=g.walk(walker.pos,step,walker.height)
            }
            fatalError("Stuck during \(label) at \(walker.pos-tower.center) height \(walker.height), stride \(stride)")
        }
        chase(.zero,tower.roof,"roof pursuit")
        chase(P(0,7),0,"return to street")
        chase(P(4,2.85),0.25,"first tread")
        chase(P(4,0),2.25,"mid-flight")
        chase(P(4,-4),tower.roof,"upper landing")
        chase(P(4,4),tower.roof,"crossing the roof beside the stairwell")
        chase(P(4,-4),tower.roof,"returning across the roof")
        chase(P(4,0),2.25,"descending to a player on the stairs")
        chase(P(0,4),0,"bottom landing")
    }
    print("Passed two-way stair pursuits, landing turns and mid-flight targets")
}
