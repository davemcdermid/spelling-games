import simd

struct IslandRandom:RandomNumberGenerator {
    var state:UInt64
    mutating func next()->UInt64 {
        state=state &* 6364136223846793005 &+ 1442695040888963407
        return state ^ (state >> 29)
    }
    mutating func between(_ low:Float,_ high:Float)->Float {
        Float.random(in:low...high,using:&self)
    }
    mutating func pick(_ choices:[Int])->Int {choices.randomElement(using:&self)!}
}

extension Island {
    // Keep the two ends of the main road on the coast while varying the bays.
    func shore(_ p:P)->Float {
        let angle=atan2(p.x,p.y)
        let waves=10*sin(3*angle+phase.x)+6*cos(7*angle+phase.y)
        return 112+sin(angle)*waves
    }
    mutating func generate(_ rng:inout IslandRandom){
        let sides:[Float]=[-1,1]
        let northRoad=Float(rng.pick([-72,-56,-40]))
        let west=Float(rng.pick([40,52,64])),east=Float(rng.pick([40,52,64]))
        for side in sides {
            villages.append(P(side*Float(rng.pick([32,44,56])),Float(rng.pick([20,32,44,56]))))
        }
        func onRoad(_ p:P,_ settlements:[P],_ margin:Float)->Bool {
            if abs(p.x)<margin {return true}
            let end=p.x<0 ? west:east
            if abs(p.x)<end+margin && (abs(p.y+24)<margin || abs(p.y-northRoad)<margin){return true}
            let village=settlements[p.x<0 ? 0:1]
            return abs(p.y-village.y)<margin && abs(p.x)<abs(village.x)+14+margin
        }
        blocks.append(Box(.zero,-1.5,550,1,550,0x15bfda,material:2))
        for i in -33...33 {
            for j in -33...33 {
                let p=P(Float(i),Float(j))*4
                let coast=shore(p)-length(p)
                if coast < -3.6 {continue}
                let road=onRoad(p,villages,2)
                let sand=coast<4
                let color=sand ? 0xf4d487:road ? (j>0 && i != 0 ? 0xd2a067:0x535c73):0x73cf46
                blocks.append(Box(p,-1,4,2,4,color,material:road || sand ? 0:1))
                if road && !sand {
                    if i==0 && abs(j)<26 {blocks.append(Box(p,0.01,0.14,0.02,2,0xffdc57))}
                    if i != 0 && j<0 {blocks.append(Box(p,0.01,2,0.02,0.14,0xffdc57))}
                }
            }
        }
        for side in sides {
            for j in -26...26 {
                let p=P(side*2.72,Float(j)*4)
                if onRoad(P(side*5,p.y),villages,2) {continue}
                blocks.append(Box(p,0.04,1.44,0.08,3.96,0xc3d1dd))
                blocks.append(Box(p-P(side*0.62,0),0.07,0.2,0.14,3.96,0xf3f2e6))
                if abs(j)%4==2 {
                    let foot=p+P(side*0.54,0)
                    walls.append((foot,0.16))
                    blocks.append(Box(foot,1.9,0.14,3.8,0.14,0x203452))
                    blocks.append(Box(foot,0.31,0.32,0.62,0.32,0x304766))
                    blocks.append(Box(p,3.86,1.3,0.14,0.22,0x203452))
                    blocks.append(Box(p-P(side*0.5,0),3.73,0.62,0.18,0.4,0xffee93,radius:0.07,material:4))
                }
            }
        }
        let palette=[0xffa15a,0x51bcd4,0xf87265,0x9187dd,0x39bc9e,0xffd465]
        for side in sides {
            for row in 1...5 {
                let columns=rng.pick([2,3,4,5])
                for col in 1...columns {
                    if col>1 && rng.between(0,1)<0.24 {continue}
                    let p=P(side*Float(col*16-4),Float(-16*row))
                    if length(p)<shore(p)-8 {
                        building(p,rng.pick([2,3,4,5,6]),rng.pick(palette))
                    }
                }
            }
        }
        for center in villages {
            for side in sides {
                for col in -1...1 {
                    let p=center+P(Float(col*15),side*10)
                    building(p,1,rng.pick([0xffda96,0xff9981,0x8ae3cb,0xfbeaab]))
                }
            }
        }
        landmarks()
        // Space the crates across districts and reserve room before growing trees.
        placeCrates(&rng)
        let groves=(0..<18).map {_ in P(rng.between(-90,90),rng.between(-88,88))}
        for i in 0..<1600 {
            let p=i<900 ? groves[i%groves.count]+P(rng.between(-19,19),rng.between(-19,19)) : P(rng.between(-116,116),rng.between(-116,116))
            if length(p)>shore(p)-7 || onRoad(p,villages,5.6) || house(p,margin:3.6) != nil || blocked(p,3.6){continue}
            if crates.contains(where:{length(p-$0)<3}) {continue}
            walls.append((p,0.52))
            let height=rng.between(3.65,5.3)
            blocks.append(Box(p,height/2,0.88,height,0.88,0x98502a,radius:0.29))
            blocks.append(Box(p,height+1,4.2,3.5,4.2,rng.pick([0x219959,0x168679,0x498c2f]),radius:1.65))
            blocks.append(Box(p+P(0.62,0),height+2.42,3.2,2.6,3.2,rng.pick([0x64c837,0x35bd78,0x96cc32]),radius:1.29))
            blocks.append(Box(p-P(1.24,0),height+1.66,2.6,2.5,2.6,0x3eb639,radius:1.22))
        }
        for i in 0..<43 where i%7 != 2 && i != 0 {
            let angle=Float(i)*2*Float.pi/43
            let dir=P(sin(angle),cos(angle))
            let p=dir*(shore(dir)+22)
            let h=rng.between(6,18)
            blocks.append(Box(p,h/2-2,20,h,18,0x497da3,angle,radius:4))
            blocks.append(Box(p,h-4,20.4,5,18.4,0x259662,angle,radius:2.45))
        }
        for _ in 0..<54 {
            let p=P(rng.between(-145,145),rng.between(-145,145))
            blocks.append(Box(p,39,17,3.8,7,0xffffff,radius:1.88,material:4))
            blocks.append(Box(p,41,10,5,6,0xffffff,radius:2.48,material:4))
        }
        for _ in 0..<440 {
            let p=P(rng.between(-110,110),rng.between(-110,110))
            if onRoad(p,villages,4) || length(p)>shore(p)-6 || house(p,margin:1) != nil || blocked(p,1) || crates.contains(where:{length(p-$0)<2}) {continue}
            blocks.append(Box(p,0.22,1.1,0.67,0.93,0x2ba451,radius:0.33))
            blocks.append(Box(p,0.58,0.23,0.23,0.23,rng.pick([0xffdf34,0xff6092]),radius:0.11))
        }
    }
    mutating func placeCrates(_ rng:inout IslandRandom){
        crates=[P(rng.between(0,1)<0.5 ? -2.5:2.5,rng.between(-6,-1))]
        for village in villages {
            crates.append(village+P(Float(rng.pick([-6,6])),rng.between(-2,2)))
        }
        for i in 0..<13 {
            let angle=(Float(i)+rng.between(0,0.6))*2*Float.pi/13
            for _ in 0..<100 {
                let a=angle+rng.between(-0.18,0.18)
                let p=P(sin(a),cos(a))*rng.between(20,96)
                if house(p,margin:1.5)==nil && !blocked(p,1.5) && crates.allSatisfy({length(p-$0)>14}){
                    crates.append(p);break
                }
            }
        }
    }
}
