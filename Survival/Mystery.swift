import simd

struct Skin {
    let name:String, price:Int, color:Int, detail:String
    init(_ name:String,_ price:Int,_ color:Int,_ detail:String){
        self.name=name;self.price=price;self.color=color;self.detail=detail
    }
    static let catalog=[
        Skin("Ocean",0,0x248ee5,"Blue cap"),
        Skin("Ember",10,0xf25a29,"Orange cap"),
        Skin("Orchid",10,0xaa56ed,"Violet cap"),
        Skin("Moon Rabbit",25,0xff7cab,"Floppy ears & tail"),
        Skin("Neon Pilot",40,0x127083,"Twin rocket pack"),
        Skin("Sun King",60,0x972347,"Gold crown & cape"),
        Skin("Star Dragon",90,0x5426bc,"Horns & glowing wings")
    ]
}
extension Game {
    var lockedGuns:[Int] {Weapon.catalog.indices.filter{bag.guns & (1<<$0)==0}}
    static let dropInterval:Float=30, descent:Float=8
    var dropProgress:Float {min(1,max(0,(time-(nextDrop-Self.dropInterval))/Self.descent))}
    func updateDrops(){
        if fallingBox != nil && dropProgress>=1 {fallingBox=nil}
        guard time>=nextDrop else{return}
        nextDrop=(floor(time/Self.dropInterval)+1)*Self.dropInterval
        guard !lockedGuns.isEmpty else{return}
        // Aim for a visible landing on open ground near the player. Widen the
        // search behind them at the coast or when rooftops block the way.
        let heading=yaw+Float.random(in:-0.23...0.23)
        for radius:Float in [20,17,13,24,30,40,55,70,90,110] {
            for i in 0..<48 {
                let angle=heading+Float((i+1)/2)*(i%2==0 ? 1:-1)*Float.pi/24
                let p=pos+P(sin(angle),-cos(angle))*radius
                if world.inRiver(p,pad:2.4) || length(p)>world.shore(p)-3 || world.house(p,margin:2.6) != nil || world.blocked(p,2.4) {continue}
                if world.guides.contains(where:{length($0.pos-p)<3}) {continue}
                if remainingBoxes.contains(where:{length(world.crates[$0]-p)<5}) {continue}
                let index=world.crates.count
                world.crates.append(p)
                remainingBoxes.insert(index)
                fallingBox=index
                return
            }
        }
    }
    var nearbyBox:Int? {
        guard ground==0 else{return nil}
        return remainingBoxes.first {$0 != fallingBox && length(world.crates[$0]-pos)<2.65 && world.clear(pos,world.crates[$0])}
    }
    func openBox(){
        guard mode == .play,let i=nearbyBox,!lockedGuns.isEmpty else{return}
        remainingBoxes.remove(i)
        activeBox=i
        keys.removeAll();nextWord();mode = .mystery
    }
    func finishBox(){
        guard mode == .mystery,!answer.isEmpty else{return}
        recordAnswer()
        if answer==word.text,let i=lockedGuns.randomElement(){
            bag.guns |= 1<<i;bag.gun=i
            note="Unlocked and equipped "+weapon.name+"!"
            if lockedGuns.isEmpty {remainingBoxes.removeAll();fallingBox=nil}
        } else {
            note="The word was "+word.text.uppercased()+". Try another box!"
        }
        activeBox=nil;mode = .result
    }
    func audioUnavailable(){
        if let i=activeBox {remainingBoxes.insert(i)}
        activeBox=nil;note="Audio unavailable. This box is still yours to try."
        mode = .result
    }
    func drawCrates(_ boxes:inout [Box]){
        for i in remainingBoxes {
            let airborne=i==fallingBox
            let t=airborne ? dropProgress:1
            let sway:Float=sin(t*Float.pi*4)*(1-t)
            let p=world.crates[i]+right*sway
            let offset=p-pos
            if length(offset)>(airborne ? 100:38) || dot(offset,forward)<0.42 {continue}
            // The canopy brakes the initial fall, then settles at a steady drift.
            let altitude=(1-t)*(3+15*(1-t)*(1-t))
            let bob=sin(time*2.6+Float(i))*0.08+altitude
            func part(_ x:Float,_ y:Float,_ z:Float,_ w:Float,_ h:Float,_ d:Float,_ c:Int,_ glow:Float=0){
                boxes.append(Box(p+right*x-forward*z,y+bob,w,h,d,c,yaw,radius:0.042,material:glow))
            }
            let gold=0xffbf23
            if airborne {
                // Domed canopy, contrasting panels and four taut suspension lines.
                for panel in -5...5 {
                    let x=Float(panel)*0.42
                    part(x,4.25-0.19*x*x,0,0.46,0.39,2.9-0.27*x*x,panel%2==0 ? 0xff5752:0xffefb0)
                }
                for side:Float in [-1,1] {
                    for edge:Float in [-1,1] {
                        let start=right*(side*0.59)+forward*(edge*0.58)
                        let end=right*(side*2.1)+forward*(edge*0.78)
                        let d=end-start
                        boxes.append(Box(p+(start+end)/2,bob+2.45,0.045,0.045,hypot(length(d),1.9),
                                         0xffedc5,atan2(-d.x,d.y),pitch:-atan2(1.9,length(d))))
                    }
                }
            }
            part(0,0.96,0,1.3,1.3,1.3,0x6326bc)
            for side:Float in [-1,1] {
                part(side*0.62,0.96,0,0.12,1.31,1.34,gold)
                part(0,0.96+side*0.61,0,1.41,0.15,1.39,gold)
            }
            part(0,1.35,0.67,0.53,0.13,0.09,0xffef79,4)
            part(-0.22,1.26,0.67,0.14,0.19,0.09,0xffef79,4)
            part(0.21,1.17,0.67,0.14,0.37,0.09,0xffef79,4)
            part(0.1,1,0.67,0.33,0.14,0.09,0xffef79,4)
            part(0,0.91,0.67,0.14,0.21,0.09,0xffef79,4)
            part(0,0.62,0.67,0.16,0.16,0.1,0xffffff,4)
            for j in 0..<4 {
                let t=time*2+Float(j)*1.57
                part(sin(t)*0.73,2.04+cos(t*2)*0.2,cos(t)*0.52,0.1,0.1,0.1,gold,4)
            }
        }
    }
}
