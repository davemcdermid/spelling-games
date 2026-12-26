struct Weapon {
    let name:String, damage:Int, delay:Float, targets:Int, range:Float
    static let grenadeIndex=7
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
