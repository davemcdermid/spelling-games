import simd

struct Skin {
    let name:String, price:Int, color:Int, detail:String
    init(_ name:String,_ price:Int,_ color:Int,_ detail:String){
        self.name=name;self.price=price;self.color=color;self.detail=detail
    }
    // Append to keep stored skin IDs stable.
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
    var nearbyBox:Int? {
        guard ground==0 else{return nil}
        return remainingBoxes.first {length(world.crates[$0]-pos)<2.65 && world.clear(pos,world.crates[$0])}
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
            if lockedGuns.isEmpty {remainingBoxes.removeAll()}
            save()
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
            let p=world.crates[i]
            let offset=p-pos
            if length(offset)>38 || dot(offset,forward)<0.42 {continue}
            let bob=sin(time*2.6+Float(i))*0.08
            func part(_ x:Float,_ y:Float,_ z:Float,_ w:Float,_ h:Float,_ d:Float,_ c:Int,_ glow:Float=0){
                boxes.append(Box(p+right*x-forward*z,y+bob,w,h,d,c,yaw,radius:0.042,material:glow))
            }
            let gold=0xffbf23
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
