struct Weapon {
    let name:String, damage:Int, delay:Float, targets:Int, range:Float
    let sound:Cue
    let tint:Int, description:String
    init(_ name:String,_ sound:Cue,_ damage:Int,_ delay:Float,_ targets:Int,_ range:Float,_ tint:Int,_ description:String){
        self.sound=sound;self.name=name;self.damage=damage;self.delay=delay
        self.targets=targets;self.range=range;self.tint=tint;self.description=description
    }
    // Saved inventories use these indices, so new items go at the end.
    static let catalog=[
        Weapon("Pistol",.pistol,1,0.46,1,32,0xff8c21,"Starter"),
        Weapon("Carbine",.carbine,3,0.21,1,32,0x42bdff,"Fast fire"),
        Weapon("Blaster",.blaster,5,0.32,3,32,0xff5436,"Up to 3 targets"),
        Weapon("SMG",.smg,2,0.09,1,21,0x77ee54,"Rapid fire"),
        Weapon("Shotgun",.shotgun,7,0.7,4,10,0xf59d43,"4 targets • close"),
        Weapon("Sniper rifle",.sniper,10,1.05,1,55,0x5fd7c9,"One hit • 4× scope"),
        Weapon("Arc cannon",.arc,4,0.27,5,25,0xc774ff,"Up to 5 targets")
    ]
}
