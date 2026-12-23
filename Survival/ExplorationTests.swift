import simd
func testExploration(){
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
    g.swipe(0,vertical:150)
    precondition(g.scopePitch==0)
    g.scoped=true
    g.keys=["w"];g.tick(0.1)
    precondition(g.scopePitch>0 && g.target()==nil)
    g.keys=["s"];g.tick(0.1)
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
    g.cycleWeapon(-1);precondition(g.bag.gun==5)
    g.equip(3);precondition(g.bag.gun==5)
    g.equip(0);precondition(g.bag.gun==0 && g.bag.ammo==5 && g.cooldown==0.4)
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
        precondition(g.world.crates.count==16 && !g.world.blocked(P(0,6),0.5))
        for p in g.world.crates {precondition(!g.world.blocked(p,0.5) && g.world.house(p)==nil)}
        precondition(g.world.relics.count==8)
        for (p,kind) in g.world.relics {
            precondition(g.world.crates.allSatisfy{length(p-$0)>=7})
            if kind == .arch {
                precondition(g.world.clear(p-P(0,3),p+P(0,3),0))
                precondition(!g.world.blocked(p,0.45))
            } else {precondition(g.world.blocked(p,0.45))}
        }
        precondition(!g.world.lines.isEmpty)
        for line in g.world.lines {
            g.pos=line.start;g.ground=line.from
            for trip in [line,line.reversed] {
                let startYaw=g.yaw
                let origin=trip.start+P(0,0.75)
                g.pos=origin
                g.zip()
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
            }
        }
        let launch=g.world.buildings[0]
        g.pos=launch.center+P(0,-5);g.ground=launch.roof
        g.jump()
        for _ in 0..<30 {g.advancePlayer(P(0,-0.1),0.02)}
        precondition(g.parachute && g.verticalSpeed >= -3)
        for _ in 0..<550 {g.advancePlayer(.zero,0.02)}
        precondition(g.feet==0 && !g.parachute)
        for home in g.world.buildings {
            let p=home.center
            g.pos=p+P(0,7);g.ground=0
            func go(_ x:Float,_ z:Float){
                let target=p+P(x,z)
                g.advancePlayer(target-g.pos,0.02)
                precondition(length(g.pos-target)<0.02,"Blocked at \(g.pos) heading to \(target) at \(g.ground) lift \(g.jumpHeight) in \(p) seed \(seed)")
            }
            go(0,4)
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
    let tower=g.world.buildings[0]
    var camera=CameraFollow()
    precondition(camera.update(limit:0,dt:0.016)==0)
    let first=camera.update(limit:4.8,dt:0.016)
    precondition(first>0 && first<1)
    precondition(camera.update(limit:0.2,dt:0.016)==0.2)
    for direction:Float in [-1,1] {
        g.pos=tower.center+P(4,-3*direction)
        g.ground=direction<0 ? 0:Building.rise
        for _ in 0..<90 {
            let before=g.scopeEye
            g.advancePlayer(P(0,direction/15),1/60)
            precondition(abs(abs(g.scopeEye-before)-0.05)<0.001,"Uneven stair movement")
        }
    }
    // Run a full pursuit at both normal and late-game movement speeds.
    for stride:Float in [0.075,0.32] {
        var walker=Zombie(tower.center+P(0,7))
        func chase(_ local:P,_ floor:Float,_ label:String){
            g.pos=tower.center+local;g.ground=floor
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
