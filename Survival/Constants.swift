// Edit here and rebuild. Distances are world units, speeds are units per second,
// durations are seconds. Keep intervals and multipliers positive.
enum Tuning {
    #if SURVIVAL_DEBUG && os(macOS)
    static let debugGame=true
    #else
    static let debugGame=false
    #endif
    // Maximum samples per pixel for scene edges. Use 1 to disable MSAA.
    static let antialiasingSamples=4
    // Extra unscoped aiming tolerance per unit of distance, horizontally and
    // vertically. 0.04 adds one unit at 25 units. Set to 0 for manual aim.
    static let autoAimFactor:Float=0.04
    enum Dog {
        static let approach:Float=4, followingGap:Float=3.5, separation:Float=12
        static let roamSpeed:Float=2.45, catchUpSpeed:Float=9
        static let biteRange:Float=4.5, holdDuration:Float=15, biteRest:Float=15
        static let warningRadius:Float=10, barkInterval:Float=4
    }
    enum Player {
        static let startingHP=5, maxHP=50
        static let healthPacks:[(name:String,hp:Int,cost:Int)]=[
            ("Bandages",10,5),("First aid kit",25,10),("Trauma kit",45,15)
        ]
        static let walkSpeed:Float=5, sprintBoost:Float=3, accelerationTime:Float=4
        static let sprintDuration:Float=30, paceCycle:Float=60
        static let jumpSpeed:Float=7.7, gravity:Float=18, descentSpeed:Float=3
        static let turnSpeed:Float=2.6, mouseSensitivity:Float=0.006
        static let tiltDegrees:Float=20, tiltSensitivity:Float=0.55
    }
    enum Enemies {
        // Higher delays slow both spawn frequency and growth of the population cap.
        static let easy=(cap:12,delay:Float(1.5))
        static let medium=(cap:25,delay:Float(1))
        static let hard=(cap:40,delay:Float(0.7))
        static let firstSpawnTime:Float=5
        static let startingLimit=2
        static let initialInterval:Float=16, minimumInterval:Float=2
        static let intervalHalfLife:Float=90, limitGrowthTime:Float=7
        static let initialSpeed:Float=1, maxSpeed:Float=4, secondsPerSpeedIncrease:Float=80
        static let separation:Float=1.2, bodyHeight:Float=2.24
        static let hitStun:Float=1
        static let hp=10, damage=3
        static let attackRange:Float=1.35, damageCooldown:Float=2, recoilTime:Float=0.25
    }
    enum Spelling {
        static let easy=3, medium=5, hard=8, retry=1
        static let streakLength=5, bonus=10
    }
    static let instructionTime:Float=5, dayLength:Float=300
    static let carSpeed:Float=3, birdSpeed:Float=6, birdRest:Float=2
    static let bearPace:Float=0.32 // radians per second
    static let dropInterval:Float=30, dropDuration:Float=8, grenadeRadius:Float=5
}

// Keep existing inventory indices stable. Append new entries at the end.
extension Weapon {
    static let catalog=[
        Weapon("Pistol",.pistol,1,0.46,1,32,0xff8c21,"Starter",price:2,initial:10),
        Weapon("Carbine",.carbine,3,0.21,1,32,0x42bdff,"Fast fire",price:4),
        Weapon("Blaster",.blaster,5,0.32,3,32,0xff5436,"Up to 3 targets",price:6),
        Weapon("SMG",.smg,2,0.09,1,21,0x77ee54,"Rapid fire",price:5),
        Weapon("Shotgun",.shotgun,7,0.7,4,10,0xf59d43,"4 targets • close",price:7),
        Weapon("Sniper rifle",.sniper,10,1.05,1,55,0x5fd7c9,"One hit • 4× scope",price:9),
        Weapon("Arc cannon",.arc,4,0.27,5,25,0xc774ff,"Up to 5 targets",price:10),
        Weapon("Grenades",.burst,10,0.65,0,0,0x89aa46,"Splash damage",price:6,pack:3,initial:3)
    ]
}

// Raw values also identify the associated canopy in co-op messages.
enum PowerUp:Int,CaseIterable,Codable {
    case swim,rapidFire,ammoRig,highJump,sprint,shield,flight
    var info:(name:String,price:Int,color:Int,detail:String) {
        switch self {
        case .swim:return ("Reef Snorkel",10,0x21c7e5,"Swim 25% faster")
        case .rapidFire:return ("Ember Belt",20,0xff722e,"Fire 20% faster")
        case .ammoRig:return ("Ammo Rig",30,0xb286ff,"Free 3rd shot + faster glide")
        case .highJump:return ("Spring Boots",40,0xa6fa42,"Jump twice as high")
        case .sprint:return ("Jet Boosters",50,0x39efff,"Sprint 50% faster")
        case .shield:return ("Sun Shield",75,0xffc128,"Block a hit every 12s")
        case .flight:return ("Dragon Wings",100,0xf470ec,"Jump again to fly for 2s")
        }
    }
}
extension Set where Element==PowerUp {
    // Accessories stack, but only deploy one canopy at a time.
    var canopy:PowerUp {self.max(by:{$0.rawValue<$1.rawValue}) ?? .swim}
}
