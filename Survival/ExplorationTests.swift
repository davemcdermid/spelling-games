import simd
func testExploration(){
    var traffic=CityCar(center:P(20,-28),paint:0,distance:15)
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
        for side in [axis,-axis,P(0,1),P(0,-1)] {
            driver.pos=center+side*3
            driver.advancePlayer(-side*6,0.05)
            precondition(dot(driver.pos-center,side)>1 && !car.overlaps(driver.pos))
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
    let seasons:[Season]=[.winter,.winter,.spring,.spring,.spring,.summer,.summer,.summer,.autumn,.autumn,.autumn,.winter]
    for month in 1...12 {
        precondition(Season.calendarSeason(month:month,southern:false)==seasons[month-1])
        precondition(Season.calendarSeason(month:month,southern:true)==seasons[(month+5)%12])
    }
    // Each ground cell must have exactly one owner, including road shoulders.
    let roads=Island(seed:17)
    // Compare indexed queries against the original exhaustive bounds test.
    let all=roads.blocks.map(CameraObstacle.init).filter{$0.top>0.92}
    var checked=0,queries=0
    for x in stride(from:-84,through:84,by:12) {
        for z in stride(from:-96,through:84,by:12) {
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
        shooter.foes[0].pos=shooter.pos+P(0,-30)
        shooter.world.obstacles=ObstacleGrid([CameraObstacle(Box(shooter.pos+P(0,-15),2,4,4,1,0))])
        precondition(shooter.target()==nil)
        print("Passed long-range, tilted shot, cover and aim assistance checks")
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
    let drops=Game()
    drops.testing=true;drops.start()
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
        precondition(drops.remainingBoxes.count==drop && drops.fallingBox != nil)
    }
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
        precondition(g.world.crates.count==16 && !g.world.blocked(P(0,6),0.5))
        for p in g.world.crates {precondition(!g.world.blocked(p,0.5) && g.world.house(p)==nil)}
        print("Wildlife",seed,g.world.birdRoutes.count,g.world.bearTrail != nil);precondition(g.world.birdRoutes.count>=3)
        for route in g.world.birdRoutes {precondition(length(route.end-route.start)>9)}
        guard let (a,b)=g.world.bearTrail else {fatalError("Missing bear trail")}
        for i in 0...16 {precondition(!g.world.blocked(a+(b-a)*(Float(i)/16),0.8))}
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
        precondition(g.world.traffic.count==8)
        var car=g.world.traffic[0]
        let start=car.pose(car.distance).0
        car.advance(0.1,player:.zero,feet:0)
        precondition(length(car.pose(car.distance).0-start)>0.29)
        let chair=g.world.furniture[1],axis=chair.room.front
        g.world.bumpFurniture(chair.position-axis*0.8,from:chair.position-axis)
        precondition(g.world.furniture[1].offset.y>chair.offset.y)
        precondition(Island.bridgeX==[0,72])
        for x in -90...90 {
            let p=P(Float(x),20)
            let deck=abs(x)<=2 || abs(x-72)<=2
            precondition(g.world.blocked(p,0.45) != deck)
        }
        for x in Island.bridgeX {
            for side:Float in [-1,1] {
                let start=P(x,20+side*12),finish=P(x,20-side*12)
                precondition(length(g.walk(start,finish-start,0).0-finish)<0.01)
                var z=Zombie(start+P(6,0))
                g.pos=finish+P(6,0)
                for _ in 0..<260 {
                    let d=g.pursuit(z)-z.pos
                    z.pos=g.walk(z.pos,d/max(1,length(d)/0.2),0).0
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
        let city=g.world.buildings.filter{$0.floors>1}
        precondition(city.count==32)
        for start in stride(from:0,to:city.count,by:4) {
            let block=city[start..<start+4]
            precondition(block.filter{$0.office}.count==1)
            precondition(Set(block.map{$0.front}).count==4)
            let center=block.reduce(P.zero){$0+$1.center}/4
            precondition(!g.world.streets.contains(center))
        }
        for b in g.world.buildings {
            let setback:Float=b.floors>1 || b.front.x != 0 ? 12:10
            let street=b.point(P(0,setback))
            let tile=P(round(street.x/4),round(street.y/4))*4
            if b.floors>1 {
                for side in [P(0,1),P(0,-1),P(1,0),P(-1,0)] {
                    precondition(!g.world.nearStreet(b.center+side*6,5.99))
                }
            }
            precondition(connected.contains(tile),"Disconnected door at \(street) seed \(seed)")
            precondition(length(g.walk(street,(4-setback)*b.front,0).0-b.point(P(0,4)))<0.01)
        }
        precondition(g.world.guides.count==5)
        for (i,guide) in g.world.guides.enumerated() {
            let p=guide.pos
            precondition(!g.world.blocked(p,0.7) && g.world.house(p)==nil)
            precondition(g.world.crates.allSatisfy{length(p-$0)>3})
            precondition(g.world.guides.prefix(i).allSatisfy{length(p-$0.pos)>25})
            // Follow the main road and turn onto each guide's street.
            for target in [P(0,p.y),p] {
                let origin=target.x==0 ? P(0,6):P(0,p.y)
                let end=g.walk(origin,target-origin,0).0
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
            precondition(g.nearbyLine==nil)
            g.zip()
            precondition(g.ride==nil)
        }
        let launch=g.world.buildings[0]
        g.pos=launch.point(P(0,-5));g.ground=launch.roof
        g.jump()
        for _ in 0..<30 {g.advancePlayer(launch.vector(P(0,-0.1)),0.02)}
        precondition(g.parachute && g.verticalSpeed >= -3)
        for _ in 0..<550 {g.advancePlayer(.zero,0.02)}
        precondition(g.feet==0 && !g.parachute)
        for home in g.world.buildings {
            let p=home.center
            g.pos=home.point(P(0,7));g.ground=0
            func go(_ x:Float,_ z:Float){
                let target=home.point(P(x,z))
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
    for guide in g.world.guides {
        g.pos=guide.pos
        precondition(!g.world.blocked(g.pos,0.45))
        precondition(g.nearbyGuide?.tip==guide.tip)
    }
    let tower=g.world.buildings.first{!$0.office && $0.floors>1}!
    for room in g.world.buildings {
        for floor in 0..<room.floors {
            let indices=room.items(at:Float(floor)*Building.rise)
            let kinds=indices.map{g.world.furniture[$0].kind}
            precondition(kinds.contains(.desk)==room.office && kinds.contains(.bed) != room.office)
            precondition(!room.office || room.floors>1)
            precondition(indices.count==6 && indices.allSatisfy{g.world.furniture[$0].room.center==room.center})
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
