import simd
func testExploration(){
    let g=Game()
    g.testing=true;g.start()
    let firstSeed=g.world.seed
    g.start()
    precondition(g.world.seed != firstSeed)
    g.bag.guns=1 | (1<<2) | (1<<5)
    g.cooldown=0.4
    g.cycleWeapon(1);precondition(g.bag.gun==2)
    g.cycleWeapon(-1);precondition(g.bag.gun==0)
    g.cycleWeapon(-1);precondition(g.bag.gun==5)
    g.equip(3);precondition(g.bag.gun==5)
    g.equip(0);precondition(g.bag.gun==0 && g.bag.ammo==20 && g.cooldown==0.4)
    g.jump();g.advancePlayer(.zero,0.1)
    precondition(g.jumpHeight>0)
    let speed=g.verticalSpeed
    g.jump();precondition(g.verticalSpeed==speed)
    for _ in 0..<60 {g.advancePlayer(.zero,0.02)}
    precondition(g.feet==0 && g.verticalSpeed==0)
    for seed:UInt64 in 1...8 {
        g.world=Island(seed:seed)
        precondition(g.world.crates.count==16 && !g.world.blocked(P(0,6),0.5))
        for p in g.world.crates {precondition(!g.world.blocked(p,0.5) && g.world.house(p)==nil)}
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
    g.pos=tower.center;g.ground=tower.roof
    var walker=Zombie(tower.center+P(0,7))
    for _ in 0..<2500 {
        let d=g.pursuit(&walker)-walker.pos
        let step=d/max(0.11,length(d))*0.11
        (walker.pos,walker.height)=g.walk(walker.pos,step,walker.height)
        if length(walker.pos-g.pos)<0.5 && walker.height==tower.roof {break}
    }
    precondition(walker.height==tower.roof && length(walker.pos-g.pos)<0.5,"Zombie stair routing at \(walker.pos), \(walker.height)")
    print("Passed procedural island, stairs, jump and weapon switching checks")
}
