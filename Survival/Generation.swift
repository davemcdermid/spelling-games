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
        // Leave land beyond both northern corners of the expanded street grid.
        let diagonal=abs(sin(2*angle))
        let corner=smoothProgress((diagonal-0.7)/0.27)
        let minimum=cos(angle)<0 ? 96+29*corner:96+10*corner
        return max(112+sin(angle)*waves,minimum)
    }
    mutating func generate(_ rng:inout IslandRandom){
        let sides:[Float]=[-1,1]
        let northRoad=Float(rng.pick([-88,-48]))
        for side in sides {
            villages.append(P(side*Float(rng.pick([32,36])),Float(rng.pick([52,56]))))
        }
        guides=[
            Guide(pos:P(-1.6,3),color:0xff8042,tip:"Mia • Spell words to earn coins!"),
            Guide(pos:villages[0]+P(-3.5,1.05),color:0x14bfa2,tip:"Kai • Zombies can climb walls!"),
            Guide(pos:P(16,northRoad+3.4),color:0xffcc27,tip:"Zoe • Zip lines only go downhill."),
            Guide(pos:villages[1]+P(-3.5,1.05),color:0xf05a99,tip:"Ivy • Boxes give guns or coins!"),
            Guide(pos:P(1.4,105),color:0x8381ef,tip:"Finn • Red dots show zombies!"),
            Guide(pos:P(-56,-48),color:0x48b9ff,tip:"Sam • Press Z on a manhole to climb down."),
            Guide(pos:P(56,-48),color:0x96cc38,tip:"Bea • Zombies can swim too!")
        ]
        layStreets()
        let palette=[0xffa15a,0x51bcd4,0xf87265,0x9187dd,0x39bc9e,0xffd465]
        // Each 2x2 block has one entrance on each of its four outer streets.
        // Reverse the pattern between blocks to break up the frontage.
        for side in sides {
            for row in 0...1 {
                for col in 0...1 {
                    let center=P(side*Float(20+40*col),Float(-28-40*row))
                    paveBlock(center)
                    // One office per block, without changing the island generator's random sequence.
                    let officeIndex=Int((seed >> (buildings.count/2)) & 3)
                    let clockwise=rng.pick([0,1])==0
                    for dx in sides {
                        for dz in sides {
                            let front=(dx==dz)==clockwise ? P(dx,0):P(0,dz)
                            building(center+P(dx,dz)*8,rng.pick([2,3,4,5,6]),rng.pick(palette),front:front,office:buildings.count%4==officeIndex)
                        }
                    }
                }
            }
        }
        for center in villages {
            for side in sides {
                for col in -1...1 {
                    let p=center+P(Float(col*16),side*10)
                    // End cottages open onto side streets, middle doors face the market.
                    let front=col==0 ? P(0,-side):P(Float(col),0)
                    building(p,1,rng.pick([0xffda96,0xff9981,0x8ae3cb,0xfbeaab]),front:front)
                }
            }
        }
        riverBridges()
        riverBanks()
        blocks.append(Box(.zero,-1.5,550,1,550,0x15bfda,material:2))
        let paving=streetCoverage()
        for i in -33...33 {
            for j in -33...33 {
                let p=P(Float(i),Float(j))*4
                let coast=shore(p)-length(p)
                if coast < -3.6 || inRiver(p) {continue}
                let road=streets.contains(p)
                let sand=coast<4 && !road
                landTiles.insert(p)
                if sand {beaches.insert(p)}
                let lane = !road && buildings.contains{$0.contains(p,margin:2.1)}
                let color=sand ? 0xf4d487:lane ? (j<0 ? 0xa4afbf:0xe6c699):0x73cf46
                terrainTile(p,color:color,grass: !sand && !lane,coverage:paving)
                if road {
                    let across=streets.contains(p+P(4,0)) || streets.contains(p-P(4,0))
                    let along=streets.contains(p+P(0,4)) || streets.contains(p-P(0,4))
                    if j<=0 || i==0 {
                        if i==0 || (abs(i)>1 && along && !across) {blocks.append(Box(p,0.01,0.14,0.02,2,0xffdc57))}
                        else if across && !along {blocks.append(Box(p,0.01,2,0.02,0.14,0xffdc57))}
                    }
                }
            }
        }
        for side in sides {
            for j in -26...26 {
                let p=P(side*(j>=26 ? 2.7:3.7),Float(j)*4)
                if inRiver(p) || streets.contains(P(side*8,p.y)) {continue}
                if p.y > -8 || p.y < -88 {
                    blocks.append(Box(p,0.04,1.4,0.08,4,0xc3d1dd))
                    blocks.append(Box(p-P(side*0.62,0),0.07,0.2,0.14,4,0xf3f2e6))
                }
                // Three pairs per city block, clear of doors and cross streets.
                let cityLamp=[-80,-68,-56,-40,-28,-16].contains(j*4)
                if (-88 ... -8).contains(p.y) ? cityLamp : abs(j)%4==2 {
                    let foot=p+P(side*0.54,0)
                    walls.append((foot,0.16))
                    blocks.append(Box(foot,1.9,0.14,3.8,0.14,0x203452))
                    blocks.append(Box(foot,0.31,0.32,0.62,0.32,0x304766))
                    blocks.append(Box(p,3.86,1.3,0.14,0.22,0x203452))
                    let bulb=p-P(side*0.5,0)
                    let lamp=V(bulb.x,3.73,bulb.y,LightGrid.streetRadius)
                    streetLights.append(lamp)
                    blocks.append(Box(bulb,lamp.y,0.62,0.18,0.4,0xffee93,radius:0.07,material:7))
                }
            }
        }
        landmarks()
        Sewer.addCovers(to:&blocks)
        cityStreets()
        decorateCoastAndVillages()
        // Space the crates across districts and reserve room before growing trees.
        placeCrates(&rng)
        let groves=(0..<18).map {_ in P(rng.between(-90,90),rng.between(-88,88))}
        let treeStart=walls.count
        for i in 0..<1600 {
            let p=i<900 ? groves[i%groves.count]+P(rng.between(-19,19),rng.between(-19,19)) : P(rng.between(-116,116),rng.between(-116,116))
            if abs(p.y-20)<14 || length(p)>shore(p)-7 || nearStreet(p,5.6) || house(p,margin:3.6) != nil || blocked(p,3.6){continue}
            if crates.contains(where:{length(p-$0)<3}) {continue}
            walls.append((p,0.7))
        }
        // Pick clearings with several neighbours, separated across the island.
        let trees=treeStart..<walls.count
        var clearings=Set<Int>()
        // Prefer dense groves, but keep all eight relics when the larger city
        // leaves only smaller groups of trees along the coast.
        for minimum in [4,2,1] where relics.count<8 {
            for i in trees where relics.count<8 {
                let p=walls[i].0
                if nearStreet(p,8) || house(p,margin:6) != nil || length(p)>shore(p)-10 {continue}
                if crates.contains(where:{length(p-$0)<7}) || relics.contains(where:{length(p-$0.0)<19}) {continue}
                var neighbours=0
                for j in trees where i != j && length_squared(p-walls[j].0)<144 {
                    neighbours+=1
                    if neighbours==4 {break}
                }
                if neighbours<minimum {continue}
                let kind=ForestRelic.allCases[relics.count%ForestRelic.allCases.count]
                relics.append((p,kind))
                clearings.insert(i)
            }
        }
        for i in trees where !clearings.contains(i) {
            let p=walls[i].0
            let firstPart=blocks.count
            let width=plantTree(p,&rng)
            if birdRoutes.count<4 || birdRoutes.last?.end==birdRoutes.last?.start {
                let top=blocks[firstPart...].max{$0.center.y+$0.size.y/2 < $1.center.y+$1.size.y/2}!
                let perch=SIMD3<Float>(top.center.x,top.center.y+top.size.y/2,top.center.z)
                if let last=birdRoutes.last,last.end==last.start {
                    let distance=length(perch-last.start)
                    if distance>9 && distance<20 {birdRoutes[birdRoutes.count-1].end=perch}
                } else if birdRoutes.count<4 && birdRoutes.allSatisfy({length($0.start-perch)>24}) {
                    birdRoutes.append(BirdRoute(start:perch,end:perch))
                }
            }
            walls[i].1=width/2
        }
        birdRoutes.removeAll{$0.start==$0.end}
        for i in trees where bearTrail==nil && !clearings.contains(i) {
            let tree=walls[i].0
            guard !nearStreet(tree,9) else{continue}
            for direction in [P(1,0),P(0,1),P(-1,0),P(0,-1)] {
                let start=tree+P(-direction.y,direction.x)*2.4-direction*4
                if (0...16).allSatisfy({!blocked(start+direction*(Float($0)*0.5),1.15)}) {
                    bearTrail=(start,start+direction*8)
                    break
                }
            }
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
            if inRiver(p,pad:1) || nearStreet(p,4) || length(p)>shore(p)-6 || house(p,margin:1) != nil || blocked(p,1) || crates.contains(where:{length(p-$0)<2}) {continue}
            blocks.append(Box(p,0.22,1.1,0.67,0.93,0x2ba451,radius:0.33,landscape:.shrub))
            blocks.append(Box(p,0.58,0.23,0.23,0.23,rng.pick([0xffdf34,0xff6092]),radius:0.11))
        }
    }
    mutating func placeCrates(_ rng:inout IslandRandom){
        crates=[P(rng.between(0,1)<0.5 ? -2.5:2.5,rng.between(-6,-1))]
        for village in villages {
            crates.append(village+P(Float(rng.pick([-8,8])),rng.between(-2,2)))
        }
        for i in 0..<13 {
            let angle=(Float(i)+rng.between(0,0.6))*2*Float.pi/13
            for _ in 0..<100 {
                let a=angle+rng.between(-0.18,0.18)
                let p=P(sin(a),cos(a))*rng.between(20,96)
                if inRiver(p,pad:2) || guides.contains(where:{length(p-$0.pos)<3}) {continue}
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
            blocks.append(Box(p+P(x*scale,0),h+y*scale,w*scale,d*scale,w*scale,color,radius:d*scale*0.32,landscape:species==1 ? .evergreen:.canopy))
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

extension Island {
    static let roadWidth:Float=6
    static let pavement:Float=3
    func streetSize(at p:P)->P {
        // Stop the approaches flush with the timber decks and the pier.
        if p.y>=104 {return P(4,4)}
        if abs(p.y-20)<=12 {
            return Self.bridgeX.contains(p.x) ? P(Self.roadWidth,4):P(4,4)
        }
        return P(repeating:Self.roadWidth)
    }
    // Rasterise once on a one-unit grid. The avenue wins at mixed junctions,
    // regardless of the order in which the street set is enumerated.
    func streetCoverage()->[P:Int] {
        var cells=[P:Int]()
        for p in streets where !inRiver(p) {
            let half=streetSize(at:p)/2
            let asphalt=p.y<=0 || p.x==0
            for x in -Int(half.x)..<Int(half.x) {
                for z in -Int(half.y)..<Int(half.y) {
                    let cell=p+P(Float(x),Float(z))
                    if asphalt || cells[cell]==nil {cells[cell]=asphalt ? 0x535c73:0xd2a067}
                }
            }
        }
        return cells
    }

    // Split only at changes of surface. Road, path and grass now share one
    // continuous ground plane instead of thin layers fighting for depth.
    mutating func terrainTile(_ p:P,color:Int,grass:Bool,coverage:[P:Int]){
        let corner=p-P(repeating:2)
        var cells=[Int]()
        for z in 0..<4 {
            for x in 0..<4 {
                cells.append(coverage[corner+P(Float(x),Float(z))] ?? color)
            }
        }
        for i in cells.indices where cells[i] != -1 {
            let paint=cells[i],x=i%4,z=i/4
            var w=1,d=1
            while x+w<4 && cells[i+w]==paint {w+=1}
            while z+d<4 && (0..<w).allSatisfy({cells[i+d*4+$0]==paint}) {d+=1}
            for row in 0..<d {
                for col in 0..<w {cells[i+row*4+col] = -1}
            }
            let size=P(Float(w),Float(d))
            let center=corner+P(Float(x),Float(z))+size/2
            let lawn=grass && paint==color
            blocks.append(Box(center,-1,size.x,2,size.y,paint,material:lawn ? 1:0,landscape:lawn ? .grass:.fixed))
        }
    }
    mutating func paveBlock(_ center:P){
        let width=Self.pavement
        let edge:Float=14+width
        for side:Float in [-1,1] {
            for i in 0..<8 {
                let t=Float(i)-3.5
                let color=i%2==0 ? 0xb7c5cf:0xc3cfd7
                let offset=(14+width/2)*side
                blocks.append(Box(center+P(t*edge/4,offset),0.012,edge/4,0.024,width,color))
                blocks.append(Box(center+P(offset,t*3.5),0.012,width,0.024,3.5,color))
            }
            let kerb=(edge-0.11)*side
            blocks.append(Box(center+P(0,kerb),0.036,edge*2,0.072,0.22,0xe5ebed))
            blocks.append(Box(center+P(kerb,0),0.036,0.22,0.072,edge*2-0.44,0xe5ebed))
        }
    }
    // Keep paved alleys inside blocks distinct from through streets.
    // Surface streets and the passages below them share every city intersection.
    static let cityRoads:Set<P> = {
        var roads=Set<P>()
        for y:Float in [-8,-48,-88] {
            for x in -20...20 {roads.insert(P(Float(x)*4,y))}
        }
        for x:Float in [-80,-40,0,40,80] {
            for y in -22 ... -2 {roads.insert(P(x,Float(y)*4))}
        }
        return roads
    }()
    mutating func layStreets(){
        func road(_ a:P,_ b:P){
            let count=Int(length(b-a)/4)
            let step=(b-a)/Float(max(1,count))
            for i in 0...count {streets.insert(a+step*Float(i))}
        }
        road(P(0,-104),P(0,108))
        let east=Self.bridgeX[1]
        road(P(east,-8),P(east,32))
        road(P(-20,8),P(east,8))
        road(P(-32,32),P(east,32))
        streets.formUnion(Self.cityRoads)
        for v in villages {
            let start=v.x<0 ? v.x+8:v.x-8
            road(P(start,32),P(start,v.y-20))
            for y in [v.y-20,v.y,v.y+20] {road(P(0,y),P(v.x+(v.x<0 ? -28:28),y))}
            for x in [v.x-28,v.x+28] {road(P(x,v.y-20),P(x,v.y+20))}
        }
    }
    func nearStreet(_ p:P,_ margin:Float)->Bool {
        let x=Int(round(p.x/4)),z=Int(round(p.y/4)),r=Int(ceil(margin/4))
        for i in x-r...x+r {
            for j in z-r...z+r {
                let q=P(Float(i*4),Float(j*4))
                if abs(p.x-q.x)<margin && abs(p.y-q.y)<margin && streets.contains(q) {return true}
            }
        }
        return false
    }
    static let bridgeX:[Float]=[0,72]
    // The channel widens into tidal pools beyond the built-up waterfront.
    func inRiver(_ p:P,pad:Float=0)->Bool {
        if abs(p.y-20)<6+pad {return true}
        guard abs(p.y-20)<10+pad else{return false}
        let x=abs(p.x)
        return (x>42-pad && x<58+pad) || (x>82-pad && x<94+pad) || x>98-pad
    }
    func riverBarrier(_ p:P,pad:Float)->Bool {
        guard inRiver(p,pad:pad) else{return false}
        return !Self.bridgeX.contains{abs(p.x-$0)<3.1-pad}
    }
    mutating func riverBanks(){
        for i in -30...30 {
            let x=Float(i*4)
            let width:Float=inRiver(P(x,28)) ? 10:6
            for side:Float in [-1,1] {
                let bank=P(x,20+side*width)
                guard length(bank)<shore(bank)-3 else{continue}
                if Self.bridgeX.contains(x) {
                    blocks.append(Box(bank+P(0,side*1.96),0.018,6.9,0.036,3.92,0x9b856c))
                    continue
                }
                // Capped stone embankments in town, rushes and cobbles downstream.
                if abs(x)<=32 {
                    let edge=bank+P(0,side*0.15)
                    blocks.append(Box(edge,-0.49,3.99,1.1,0.52,0x748494))
                    blocks.append(Box(edge,0.08,3.96,0.14,0.66,0xe1d1ac))
                }
                if (abs(x)>32 || i%3==0) && abs(x-Self.bridgeX[1])>4 {
                    for j in 0...3 {
                        let k=Float(j),foot=bank+P(k*0.52-0.9,-side*(0.42+0.17*sin(x+k)))
                        blocks.append(Box(foot,-0.79,0.86,0.76,0.92,j%2==0 ? 0x857d73:0xa5a294,k,radius:0.32))
                        let h:Float=1.12+0.32*cos(x+3*k)
                        blocks.append(Box(foot,-0.75+h/2,0.09,h,0.09,0x54883b))
                        blocks.append(Box(foot,h-0.74,0.15,0.32,0.15,0x8a4d26,radius:0.07))
                    }
                }
            }
        }
    }
    mutating func riverBridges(){
        for x in Self.bridgeX {
            let paint=x==0 ? 0xb33e32:0x187b89
            let center=P(x,20)
            blocks.append(Box(center,-0.28,7,0.56,12,0x384861))
            for i in 0..<24 {
                let point=P(x,14.25+Float(i)*0.5)
                blocks.append(Box(point,0.025,6.8,0.05,0.485,i%2==0 ? 0xc98953:0xe2aa69))
            }
            for side:Float in [-1,1] {
                let edge=center+P(side*3.26,0)
                for h:Float in [0.38,1.04] {
                    blocks.append(Box(edge,h,0.19,0.17,12,paint))
                }
                blocks.append(Box(edge,1.16,0.27,0.09,12,0xffc153))
                for i in -3...3 {
                    let foot=edge+P(0,Float(i)*2)
                    let end=abs(i)==3
                    blocks.append(Box(foot,0.5,0.32,end ? 3:1.7,0.32,paint))
                    if end {
                        blocks.append(Box(foot,2.16,0.48,0.55,0.48,0xffdd82,radius:0.08,material:4))
                        blocks.append(Box(foot,2.5,0.64,0.14,0.64,0x263d55))
                    }
                }
            }
        }
    }
}

extension Island {
    func bridgeTarget(from a:P,to b:P)->P? {
        // Only detour around bridge railings. Open water is a direct route.
        for x in Self.bridgeX {
            let onDeck=inRiver(a) && abs(a.x-x)<3.1
            let goalDeck=inRiver(b) && abs(b.x-x)<3.1
            let bank:Float=(a.y<20 ? 13:27)
            if onDeck {
                if goalDeck {return b}
                return P(x,b.y<20 ? 13:27)
            }
            if goalDeck {
                if abs(a.x-x)<2.5 {return b}
                if abs(a.y-20)<6.6 {return P(a.x,bank)}
                return P(x,bank)
            }
            if abs(a.y-20)<6.6 && (a.x-x)*(b.x-x)<0 {
                return P(x+(a.x<x ? -4:4),b.y<20 ? 13:27)
            }
        }
        return nil
    }
}

extension Island {
    static let tileSize:Float=4
    static func swimBase(_ time:Float)->Float {-2.18+0.06*sin(time*4)}
    static let swimLimit=2.5*tileSize
    func onPier(_ p:P)->Bool {abs(p.x)<1.7 && p.y>111 && p.y<124.3}
    func tileCenter(_ p:P)->P {P(round(p.x/4),round(p.y/4))*4}
    func ocean(_ p:P)->Bool {
        length_squared(p)>90*90 && !onPier(p) && !landTiles.contains(tileCenter(p)) && !inRiver(p)
    }
    // Measure from the edge of the actual rendered square, including its corners.
    func tileDistance(_ p:P,_ center:P)->Float {
        length(p-center-clamp(p-center,min:P(repeating:-2),max:P(repeating:2)))
    }
    func nearBeach(_ p:P)->Bool {
        let center=tileCenter(p)
        for x in -3...3 {
            for y in -3...3 {
                let tile=center+P(Float(x),Float(y))*4
                if beaches.contains(tile) && tileDistance(p,tile)<=Self.swimLimit {return true}
            }
        }
        return false
    }
    func water(_ p:P)->Bool {
        riverBarrier(p,pad:0) || ocean(p)
    }
    func canSwimStep(from:P,to:P)->Bool {
        if abs(to.y-20)<6.45 && Self.bridgeX.contains(where:{abs(abs(to.x-$0)-3.26)<0.61}) {return false}
        if inRiver(to) {
            // The river mask extends past both mouths. Keep the offshore limit.
            return length_squared(to)<90*90 || length(to)<=shore(to) || nearBeach(to)
        }
        if inRiver(from) {return !ocean(to) || nearBeach(to)}
        let wet=ocean(to),wasWet=ocean(from)
        if wet != wasWet {
            let dry=wet ? from:to
            if onPier(dry) || !beaches.contains(tileCenter(dry)) {return false}
        }
        return !wet || nearBeach(to)
    }
    func mooring(_ direction:P,radius:Float)->P {
        var p=direction*(shore(direction)+5*Self.tileSize+radius)
        while landTiles.contains(where:{tileDistance(p,$0)<5*Self.tileSize+radius}) {p+=direction}
        return p
    }
}
