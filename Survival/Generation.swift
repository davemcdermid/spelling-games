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
        guides=[
            Guide(pos:P(-1.6,3),color:0xff8042,tip:"Mia • Spell words to earn coins!"),
            Guide(pos:villages[0]+P(0,2.3),color:0x14bfa2,tip:"Kai • Zombies can climb walls!"),
            Guide(pos:P(16,northRoad+1),color:0xffcc27,tip:"Zoe • Zip lines only go downhill."),
            Guide(pos:villages[1]+P(0,2.3),color:0xf05a99,tip:"Ivy • Gold boxes hold weapons!"),
            Guide(pos:P(1.4,105),color:0x8381ef,tip:"Finn • Red dots show zombies!")
        ]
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
        decorateCoastAndVillages()
        // Space the crates across districts and reserve room before growing trees.
        placeCrates(&rng)
        let groves=(0..<18).map {_ in P(rng.between(-90,90),rng.between(-88,88))}
        let treeStart=walls.count
        for i in 0..<1600 {
            let p=i<900 ? groves[i%groves.count]+P(rng.between(-19,19),rng.between(-19,19)) : P(rng.between(-116,116),rng.between(-116,116))
            if length(p)>shore(p)-7 || onRoad(p,villages,5.6) || house(p,margin:3.6) != nil || blocked(p,3.6){continue}
            if crates.contains(where:{length(p-$0)<3}) {continue}
            walls.append((p,0.7))
        }
        // Pick clearings with several neighbours, separated across the island.
        let trees=treeStart..<walls.count
        var clearings=Set<Int>()
        for i in trees {
            let p=walls[i].0
            if onRoad(p,villages,8) || house(p,margin:6) != nil || length(p)>shore(p)-10 {continue}
            if crates.contains(where:{length(p-$0)<7}) || relics.contains(where:{length(p-$0.0)<19}) {continue}
            var neighbours=0
            for j in trees where i != j && length_squared(p-walls[j].0)<144 {
                neighbours+=1
                if neighbours==4 {break}
            }
            if neighbours<4 {continue}
            let kind=ForestRelic.allCases[relics.count%ForestRelic.allCases.count]
            relics.append((p,kind))
            clearings.insert(i)
            if relics.count==8 {break}
        }
        for i in trees where !clearings.contains(i) {
            let p=walls[i].0
            let width=plantTree(p,&rng)
            walls[i].1=width/2
        }
        for i in clearings.sorted(by:>) {walls.remove(at:i)}
        for (p,kind) in relics {forestRelic(kind,at:p)}
        for (index,angle) in [Float(0.96),2.69,4.22,5.91].enumerated(){
            offshoreShip(angle,cargo:index%2==0)
        }
        for _ in 0..<54 {
            let p=P(rng.between(-145,145),rng.between(-145,145))
            blocks.append(Box(p,39,17,3.8,7,0xffffff,radius:1.88,material:6))
            blocks.append(Box(p,41,10,5,6,0xffffff,radius:2.48,material:6))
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
                if guides.contains(where:{length(p-$0.pos)<3}) {continue}
                if house(p,margin:1.5)==nil && !blocked(p,1.5) && crates.allSatisfy({length(p-$0)>14}){
                    crates.append(p);break
                }
            }
        }
    }
}

enum ForestRelic:CaseIterable {case owl,crystals,sword,arch}

extension Island {
    mutating func plantTree(_ p:P,_ rng:inout IslandRandom)->Float {
        let species=rng.pick([0,1,1,2,2,2,3])
        let scale=rng.between(0.86,1.17)
        let trunk:Float=[0.46,0.75,0.92,1.3][species]
        let width=trunk*scale
        let base:Float=[3.7,4.3,4.8,6.9][species]
        let h=base*scale
        let bark=species==0 ? 0xeee3c7:species==3 ? 0x683e2c:0x89502d
        blocks.append(Box(p,h/2,width,h,width,bark,radius:width*0.25))
        func crown(_ x:Float,_ y:Float,_ w:Float,_ d:Float,_ color:Int){
            blocks.append(Box(p+P(x*scale,0),h+y*scale,w*scale,d*scale,w*scale,color,radius:d*scale*0.32))
        }
        switch species {
        case 0:
            for i in 1...3 {
                blocks.append(Box(p,Float(i)*0.83,width+0.01,0.095,width+0.01,0x484249))
            }
            crown(0,0.57,2.45,2.14,0x79b636)
            crown(0,1.88,1.73,1.52,0xb7dd4e)
        case 1:
            crown(0,0.3,3.7,1.7,0x116152)
            crown(0,1.68,2.85,1.65,0x167960)
            crown(0,3.02,1.94,1.6,0x25975f)
            crown(0,4.25,1.06,1.44,0x43b977)
        default:
            let wide:Float=species==3 ? 1.25:1
            crown(0,1,4.2*wide,3.5,rng.pick([0x219959,0x168679,0x498c2f]))
            crown(0.62,2.42,3.2*wide,2.6,rng.pick([0x64c837,0x35bd78,0x96cc32]))
            crown(-1.24,1.66,2.6*wide,2.5,0x3eb639)
        }
        if rng.pick([0,1,2,3])==0 {
            for n in 0..<3 {
                let base=p+P(Float(n-1)*0.48,width/2+0.38+Float(n%2)*0.35)
                let stem:Float=n==1 ? 0.42:0.27
                blocks.append(Box(base,stem/2,0.13,stem,0.13,0xffebc9))
                blocks.append(Box(base,stem,0.4,0.16,0.4,0xe23b30))
                blocks.append(Box(base,stem+0.12,0.21,0.09,0.21,0xffeda7))
            }
        }
        return width
    }
    mutating func forestRelic(_ kind:ForestRelic,at p:P){
        let rock=0x536078,stone=0x8696a0,moss=0x589b37,gold=0xffbd32,light=0x68fff0
        func part(_ x:Float,_ y:Float,_ z:Float,_ w:Float,_ h:Float,_ d:Float,_ c:Int,_ glow:Float=0){
            blocks.append(Box(p+P(x,z),y,w,h,d,c,radius:0.065,material:glow))
        }
        if kind != .arch {
            walls.append((p,1.3))
            part(0,0.3,0,2.6,0.6,2.6,rock)
            part(0,0.64,0,2.65,0.14,2.65,moss)
        }
        switch kind {
        case .owl:
            part(0,1.69,0,1.74,2,1.43,stone)
            part(0,3.22,0,2.44,1.54,1.69,rock)
            for side:Float in [-1,1] {
                part(side,4,0,0.45,0.72,1.55,stone)
                part(side,1.92,0,0.51,1.64,1.38,rock)
                for face:Float in [-1,1] {
                    part(side*0.59,3.33,face*0.86,0.86,0.84,0.15,stone)
                    part(side*0.59,3.33,face*0.98,0.46,0.48,0.14,gold,4)
                    part(side*0.59,3.33,face*1.07,0.18,0.28,0.08,rock)
                }
                part(0,2.87,side*0.93,0.32,0.45,0.4,gold)
            }
        case .crystals:
            for j in 0..<5 {
                let a=Float(j)*1.57
                let q=j==4 ? p:p+P(sin(a),cos(a))*0.87
                let h:Float=[1.4,2.3,1.85,2.8,3.95][j]
                blocks.append(Box(q,0.68+h/2,0.65,h,0.65,j%2==0 ? 0x7650da:0x248acc,a+0.4,material:3))
                blocks.append(Box(q,0.69+h,0.48,0.48,0.48,light,a,material:4,pitch:0.78))
            }
        case .sword:
            blocks.append(Box(p,1.1,2.44,1.56,2.42,stone,radius:0.61))
            part(0,3,0,0.7,2.5,0.23,0xd1f7ff)
            part(0,3,0,0.13,2.46,0.26,light,4)
            part(0,4.24,0,2.46,0.36,0.52,gold)
            part(0,4.92,0,0.37,1.18,0.37,0x513356)
            part(0,5.63,0,0.55,0.49,0.55,gold)
            part(0,4.22,0,0.55,0.57,0.66,0xff4176,4)
        case .arch:
            for side:Float in [-1,1] {
                walls.append((p+P(side*1.82,0),0.65))
                for i in 0..<5 {
                    part(side*1.82,Float(i)+0.5,0,i==0 ? 1.3:1,0.98,1.3,i%2==0 ? rock:stone)
                }
                part(side*1.82,2.5,0,0.23,0.67,1.36,light,4)
                part(side*1.25,4.28,0,0.52,0.69,1.23,stone)
            }
            part(0,5,0,5.3,0.72,1.59,rock)
            part(0,5.41,0,5.38,0.19,1.63,moss)
            part(0,4.92,0,0.77,1.02,1.7,gold)
            part(0,4.92,0,0.38,0.54,1.74,light,4)
        }
    }
}
