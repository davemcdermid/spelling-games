struct Weapon {
    let name:String, damage:Int, delay:Float, targets:Int, range:Float
    static let grenadeIndex=7
    // Preserve the ammo shop and inventory indices for keys 2–9.
    static let batIndex=catalog.count
    static let all=catalog+[Weapon("Baseball bat",.batThud,1,0.55,1,2.4,0xf6c783,"Melee",price:0,pack:0,initial:0)]
    let price:Int, pack:Int, initial:Int
    let sound:Cue
    let tint:Int, description:String
    init(_ name:String,_ sound:Cue,_ damage:Int,_ delay:Float,_ targets:Int,_ range:Float,_ tint:Int,_ description:String,price:Int,pack:Int=20,initial:Int=5){
        self.price=price;self.pack=pack;self.initial=initial
        self.sound=sound;self.name=name;self.damage=damage;self.delay=delay
        self.targets=targets;self.range=range;self.tint=tint;self.description=description
    }
    // Saved inventories use these indices, so new items go at the end.

}
