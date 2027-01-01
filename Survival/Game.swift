import Foundation
import simd
typealias P = SIMD2<Float>
typealias V = SIMD4<Float>
enum Grade {case easy,medium,hard}
struct Spelling {
    let text:String, grade:Grade, phrase:String, meaning:String
    var prompt:String {phrase.isEmpty ? text : text+". "+phrase+" [[slnc 1000]] "+text+"."}
}
struct Bag:Equatable {
    static let shirtColor=0x248ee5
    var coins=0, guns=1 | (1<<Weapon.grenadeIndex), gun=0
    var powerUps=Set<PowerUp>()
    // Keep earned coins separate so rewards never add to the unlimited balance.
    var spendingBalance:Int {Tuning.debugGame ? Int.max:coins}
    var coinLabel:String {Tuning.debugGame ? "∞":String(coins)}
    mutating func spend(_ cost:Int){
        if !Tuning.debugGame {coins-=cost}
    }
    private(set) var rounds=Weapon.catalog.map{$0.initial}
    var usingBat:Bool {gun==Weapon.batIndex}
    var canScope:Bool {!usingBat && gun != Weapon.grenadeIndex}
    var empty:Bool {!usingBat && ammo==0}
    func owns(_ i:Int)->Bool {i==Weapon.batIndex || guns & (1<<i) != 0}
    private var rigShots=Weapon.catalog.map{_ in 0}
    mutating func consumeRound(){
        guard !usingBat,!Tuning.debugGame else{return}
        if powerUps.contains(.ammoRig) {
            rigShots[gun]=(rigShots[gun]+1)%3
            if rigShots[gun]==0 {return}
        }
        ammo-=1
    }
    mutating func refill(_ i:Int){rounds[i]+=Weapon.catalog[i].pack}
    var ammo:Int {
        get {usingBat ? 0:rounds[gun]}
        set {if !usingBat {rounds[gun]=newValue}}
    }
}
enum Landscape:Float {case fixed,grass,canopy,evergreen,roof,shrub}
struct Box {
    var center:V, size:V, style:V
    init(_ p:P,_ y:Float,_ w:Float,_ h:Float,_ d:Float,_ color:Int,_ angle:Float=0, radius:Float=0, material:Float=0, pitch:Float=0, landscape:Landscape = .fixed){
        style=V(radius,material,pitch,landscape.rawValue)
        center=V(p.x,y,p.y,angle)
        size=V(w,h,d,Float(color))
    }
}
struct Island {
    var blocks=[Box]()
    var crates=[P]()
    var relics=[(P,ForestRelic)]()
    let seed:UInt64
    let phase:P
    var landTiles=Set<P>(),beaches=Set<P>()
    var streets=Set<P>()
    var streetLights=[V]()
    var docks=[P]() // Landward ends of west-facing piers.
    var villages=[P]()
    var guides=[Guide]()
    var obstacles=ObstacleGrid()
    private(set) var cameraBlockCount=0
    var walls=[(P,Float)]()
    var lines=[ZipLine]()
    var buildings=[Building]()
    var traffic=[CityCar]()
    var moorings=[(P,Float)]()
    var whaleLoop=[P]()
    var bearTrails=[(P,P)]()
    var birdRoutes=[BirdRoute]()
    var furniture=[Furnishing]()
    init(seed:UInt64=UInt64.random(in:1...UInt64.max)){
        self.seed=seed
        var rng=IslandRandom(state:seed)
        phase=P(rng.between(0,6.28),rng.between(0,6.28))
        generate(&rng)
        cameraBlockCount=blocks.count
        obstacles=ObstacleGrid(blocks.map(CameraObstacle.init).filter{$0.top>0.92})
        // Thin cables should not push the camera into first person on a ride.
        connectRoofs()
    }
    func blocked(_ p:P,_ pad:Float,_ height:Float=0)->Bool {
        riverBarrier(p,pad:pad) || solidObstacle(p,pad,height)
    }
    func solidObstacle(_ p:P,_ pad:Float,_ height:Float,allowOcean:Bool=false)->Bool {
        if Stadium.blocked(p,pad) {return true}
        if Lighthouse.extent(p-Lighthouse.center)<3.4+pad && height<Lighthouse.top {return true}
        if !allowOcean && length_squared(p)>96*96 && length(p)>shore(p) && !onPier(p) {return true}
        if let b=house(p,margin:pad),b.solid(p,pad,height) {return true}
        return walls.contains { abs(p.x-$0.0.x)<$0.1+pad && abs(p.y-$0.0.y)<$0.1+pad }
    }
    func meleeClear(_ a:P,_ b:P,_ height:Float)->Bool {
        // Attack range and vertical reach are checked by the caller. The
        // terraces are a walkable surface here, but a mast still blocks a hit.
        if Stadium.blocked(a,0.1) || Stadium.blocked(b,0.1) {
            for i in 0...8 {
                let p=a+(b-a)*(Float(i)/8)
                if Stadium.hitsMast(p,pad:0.1) || Stadium.terrace(p)>height+1.35 {return false}
            }
            return true
        }
        return clear(a,b,height)
    }
    func clear(_ a:P,_ b:P,_ height:Float=0)->Bool {
        if Lighthouse.near(a) && Lighthouse.near(b) {
            return Lighthouse.clear(a,b,height)
        }
        let steps=Int(length(b-a)*3)+1
        for i in 1..<steps where solidObstacle(a+(b-a)*Float(i)/Float(steps),0.1,height,allowOcean:true){return false}
        return true
    }
}
enum Mode {case intro,play,map,pause,spell,shop,dead,mystery,boxWait,result,review}
struct ZombieLook:Equatable {
    // Sample once so turns, damage and animation never reroll the outfit.
    let skin=[0x8ed637,0x98ce50,0x79d766,0xa4da48].randomElement()!
    let shirt=[0x854acb,0x674ec2,0x9d4ca8,0x4865ba,0x7649a2].randomElement()!
    let hair=[0x154750,0x27385a,0x29493e,0x383054].randomElement()!
    let fringe=Int.random(in:0..<4)
    let patch=Int.random(in:0..<4)
    let cadence=Float.random(in:5.65...6.35)
    let phase=Float.random(in:0..<(2 * .pi))
}

struct Zombie {
    var focus:Teammate?
    var focusSlot:Int?
    var remoteFocus:P?
    var id=UUID()
    let look=ZombieLook()
    static let maxHP=Tuning.Enemies.hp
    var pos:P
    var navigation=ChaseRoute()
    var ladder:LadderTrip?
    var underground:Bool {ladder != nil || height<0}
    var lighthouseWall:P?
    var climb:(building:Building,normal:P)?
    var stunnedUntil:Float=0
    var hp=Zombie.maxHP
    var height:Float=0, recoil:Float=0,detourUntil:Float=0
    static let emergenceDuration:Float=1.8
    let spawnedAt:Float
    func emergence(_ time:Float)->Float {
        min(1,max(0,(time-spawnedAt)/Self.emergenceDuration))
    }
    func bodyBase(in world:Island,time:Float)->Float {
        let t=emergence(time)
        if t<1 {
            // Break the surface, pull up to the waist, then push off the ground.
            return world.beachHeight(pos)-2.36+0.72*smoothProgress(t/0.33)+0.86*smoothProgress((t-0.29)/0.36)
                + 0.78*smoothProgress((t-0.64)/0.36)
        }
        guard height==0 else{return height}
        return world.water(pos) ? Island.swimBase(time):world.beachHeight(pos)
    }
    func facing(_ target:P)->Float {
        let direction=lighthouseWall.map{-$0} ?? climb.map { -$0.normal } ?? (target-pos)
        return atan2(direction.x,-direction.y)
    }
    init(_ p:P,spawnedAt:Float = -.infinity){pos=p;self.spawnedAt=spawnedAt}
}
func smoothProgress(_ value:Float)->Float {
    let t=min(1,max(0,value))
    return t*t*(3-2*t)
}

struct Pace {
    var elapsed:Float=0, movingTime:Float=0
    var sprintFraction:Float {
        let ramp=elapsed<Tuning.Player.sprintDuration ? smoothProgress(elapsed/Tuning.Player.accelerationTime):1-smoothProgress((elapsed-Tuning.Player.sprintDuration)/Tuning.Player.accelerationTime)
        return min(ramp,smoothProgress(movingTime/Tuning.Player.accelerationTime))
    }
    static let maximum=Tuning.Player.walkSpeed+Tuning.Player.sprintBoost
    var speed:Float {speed(boosted:false)}
    func speed(boosted:Bool)->Float {
        let peak=boosted ? Self.maximum*1.5:Self.maximum
        return Tuning.Player.walkSpeed+(peak-Tuning.Player.walkSpeed)*sprintFraction
    }
    mutating func advance(_ dt:Float){
        elapsed=(elapsed+dt).truncatingRemainder(dividingBy:Tuning.Player.paceCycle)
        movingTime=min(Tuning.Player.accelerationTime,movingTime+dt)
    }
}

struct Guide {
    let home:P, color:Int, tip:String
    var pos:P, direction=P.zero
    var remaining:Float=0
    init(pos:P,color:Int,tip:String){
        self.pos=pos;home=pos;self.color=color;self.tip=tip
    }
}

extension Island {
    mutating func wander(_ dt:Float,player:P?){
        for i in guides.indices {
            var guide=guides[i]
            defer {guides[i]=guide}
            if let player,length(player-guide.pos)<3.2 {
                guide.direction = .zero;guide.remaining=0
                continue
            }
            guide.remaining-=dt
            if guide.remaining<=0 {
                let angle=Float.random(in:0..<(2 * .pi))
                guide.direction=P(cos(angle),sin(angle))
                guide.remaining=Float.random(in:1...3.5)
            }
            let next=guide.pos+guide.direction*min(dt*1.2,0.2)
            if length(next-guide.home)>7 || blocked(next,0.5) || house(next,margin:0.5) != nil ||
                traffic.contains(where:{$0.overlaps(next)}) || crates.contains(where:{length(next-$0)<1.1}) {
                guide.direction = .zero;guide.remaining=0
            } else {guide.pos=next}
        }
    }
}

class Game {
    var coop:Coop?
    var lanNote=""
    var keepDisplayAwake:Bool {
        [.play,.spell,.mystery,.boxWait,.shop,.result,.map].contains(mode) || (mode == .review && coop?.running==true)
    }
    var downed:Bool {coop != nil && hp==0}
    var guest:Bool {coop?.host == false}
    func immobilized(_ z:Zombie)->Bool {
        time<z.stunnedUntil || dog.heldZombie==z.id
    }
    func damageEnemy(_ i:Int,_ damage:Int){
        guard damage>0 else{return}
        foes[i].stunnedUntil=time+Tuning.Enemies.hitStun
        if guest {coop?.send(.hit(foes[i].id,damage))}
        else {foes[i].hp-=damage}
    }
    var nearbyGuide:Guide? {
        guard !underground,feet<2, !scoped else{return nil}
        return world.guides.first{length(pos-$0.pos)<3.2}
    }
    var weapon:Weapon {Weapon.all[bag.gun]}
    private var batStart:Float = -.infinity
    var batPhase:Float {min(1,max(0,(time-batStart)/Weapon.all[Weapon.batIndex].delay))}
    var flightRemaining:Float=0,shieldReadyAt:Float=0
    var flying:Bool {flightRemaining>0}
    var canFly:Bool {
        guard bag.powerUps.contains(.flight),jumpHeight>0,!parachute,!pierJump,
              !underground,!climbingOut,ride==nil,!world.onPier(pos) else{return false}
        if let room=world.house(pos,margin:0.95) {return room.roofAccessible && ground==room.roof}
        return !Lighthouse.near(pos) && !Stadium.near(pos)
    }
    var shieldStatus:String? {
        guard bag.powerUps.contains(.shield) else{return nil}
        return time>=shieldReadyAt ? "Shield ready":"Shield in \(Int(ceil(shieldReadyAt-time)))s"
    }
    var flightStatus:String? {
        if flying {return "Flying · \(Int(ceil(flightRemaining)))s"}
        if canFly {return "Jump again to fly"}
        return nil
    }
    var boosterThrust:Float {
        guard bag.powerUps.contains(.sprint),jumpHeight==0,!parachute,!swimming,ride==nil,ladder==nil else{return 0}
        return pace.sprintFraction
    }
    var movementSpeed:Float {
        if flying {return 10}
        if parachute {return Tuning.debugGame ? Pace.maximum:(bag.powerUps.contains(.ammoRig) ? 8:5)}
        if swimming {return Tuning.debugGame ? Pace.maximum:(bag.powerUps.contains(.swim) ? 3.75:3)}
        let boosted=bag.powerUps.contains(.sprint)
        if Tuning.debugGame && !boosted {return Pace.maximum}
        return pace.speed(boosted:boosted && jumpHeight==0)
    }
    var sniper:Bool {bag.gun==5}
    var dog=Companion()
    lazy var world=Island()
    var seasonChoice=Season.auto {
        didSet {season=seasonChoice == .auto ? Season.current:seasonChoice;saveSettings()}
    }
    private(set) var season=Season.current
    var streak=0
    var streakLabel:String {"Streak \(streak)/\(Tuning.Spelling.streakLength)   •   +\(Tuning.Spelling.bonus) bonus coins"}
    var bag=Bag(), keys=Set<String>()
    var teamSummary=false
    var practicing=false
    var attempts=0,correctAnswers=0,coinsEarned=0
    var accuracy:String {attempts==0 ? "No attempts":"\(100*correctAnswers/attempts)% correct (\(correctAnswers)/\(attempts))"}
    var runSummary:String {"Spelling   "+accuracy+"     •     \(coinsEarned) coins earned"}
    var shortRuns=0
    private(set) var assisted=false
    var offerAssist:Bool {shortRuns>=2 && coop==nil}
    func earn(_ coins:Int){
        bag.coins+=coins
        coinsEarned+=coins
    }
    var rearDanger:Bool {
        guard !downed,mode == .play else{return false}
        let facing=forward
        return foes.contains { z in
            let offset=z.pos-pos
            return !immobilized(z) && length_squared(offset)<36 && dot(offset,facing)<0 && abs(z.height-feet)<1.6 &&
                z.underground==underground && z.emergence(time)>=1 &&
                (underground ? Sewer.clear(pos,z.pos):world.meleeClear(pos,z.pos,ground))
        }
    }
    var helpOpen=false,bestTimesOpen=false
    var mode=Mode.intro {
        didSet {if mode != .pause {helpOpen=false};if mode != .intro {bestTimesOpen=false}}
    }
    var endRunLabel:String {
        guard let team=coop else{return "End Game"}
        return team.host ? "End Team Game":"Leave Game"
    }
    let maxHP=Tuning.Player.maxHP
    var hp=Tuning.Player.startingHP {
        didSet {if oldValue != hp {coop?.healthChanged(hp)}}
    }
    var pos=P(0,6), yaw:Float=0, time:Float=0, hurt:Float=0, cooldown:Float=0, spawn:Float=0
    var waterMotion:WaterMotion?
    var splash:Splash?
    var swimming:Bool {ground==0 && jumpHeight==0 && ride==nil && world.water(pos)}
    var pace=Pace()
    var boardingScope:Float?
    var boardingOrigin=P.zero, boardingTurn:Float=0
    var sewerAccess=Sewer.covers[0]
    var tunnelRoutes=Sewer.Routes(),accessRoutes=Sewer.Routes()
    var ladder:LadderTrip?
    var ride:ZipLine?, rideTime:Float=0, parachute=false
    var landingTime:Float=0
    static let deathDuration:Float=3.5
    var deathTime=Game.deathDuration
    var showingDeath:Bool {mode == .dead && deathTime<Self.deathDuration}
    var pierJump=false
    var ground:Float=0, jumpHeight:Float=0, verticalSpeed:Float=0
    var explosions=[Explosion]()
    var grenade:Grenade?
    private var searchedThisTick=false
    var foes=[Zombie](), kills=0, tab=0
    var word=WordList.defaultList.words[0], answer="", note="", hint=false
    var retry=false
    var stick=P.zero
    var scoped=false {
        didSet {
            if !scoped {scopePitch=0}
            else if !oldValue {scopePitch=cameraPitch}
        }
    }
    var scopePitch:Float=0
    private(set) var cameraPitch:Float=0
    func levelView(){if scoped {scopePitch=0} else {cameraPitch=0}}
    var scopeEye:Float {feet+1.2*(1-immersion)}
    func aimVertical(_ delta:Float){
        guard mode == .play else{return}
        if !scoped {
            let limit=Float.pi*Tuning.Player.tiltDegrees/180
            cameraPitch=max(-limit,min(limit,cameraPitch+delta*Tuning.Player.tiltSensitivity))
            return
        }
        let limit=Float.pi*0.44
        scopePitch=max(-limit,min(limit,scopePitch+delta*sensitivity))
    }
    var sensitivity:Float {scoped ? (sniper ? 0.18:0.36):1}
    func swipe(_ points:Float,vertical:Float=0){
        guard !downed,coop?.reconnecting != true else{return}
        aimVertical(vertical*Tuning.Player.mouseSensitivity)
        if mode == .play {yaw += points*Tuning.Player.mouseSensitivity*sensitivity}
    }
    var forward:P {P(sin(yaw),-cos(yaw))}
    var right:P {P(cos(yaw),sin(yaw))}
    var remainingBoxes=Set<Int>()
    var fallingBox:Int?
    var nextDrop=Game.dropInterval
    var activeBox:Int?
    var progress=ProgressLog()
    var wordSessions=[WordList:WordSession]()
    private var soundOutput:((Cue)->Void)?
    var playSound:((Cue)->Void)? {
        get {effects ? soundOutput:nil}
        set {soundOutput=newValue}
    }
    var strideDistance:Float=0
    var leftFoot=true
    var testing=false
    var bestTimes=[Int]()
    static let scoreKey="survivalSeconds.v1"
    func recordTime(_ seconds:Int, defaults:UserDefaults?){
        bestTimes.append(seconds)
        bestTimes=Array(bestTimes.sorted(by:>).prefix(5))
        defaults?.set(bestTimes,forKey:Game.scoreKey)
    }
    // Only active survival time advances the difficulty.
    enum Difficulty:String,CaseIterable {
        case easy="Easy",medium="Medium",hard="Hard"
        var settings:(cap:Int,delay:Float) {self == .easy ? Tuning.Enemies.easy:self == .medium ? Tuning.Enemies.medium:Tuning.Enemies.hard}
        var cap:Int {settings.cap}
        var delay:Float {settings.delay}
    }
    private var preferences:UserDefaults?
    func loadSettings(_ defaults:UserDefaults){
        preferences=nil
        let saved=defaults.dictionary(forKey:"survivalSettings") ?? [:]
        showLength=saved["length"] as? Bool ?? false
        effects=saved["effects"] as? Bool ?? true
        difficulty=Difficulty(rawValue:saved["difficulty"] as? String ?? "") ?? .medium
        seasonChoice=Season(rawValue:saved["season"] as? String ?? "") ?? .auto
        preferences=defaults
    }
    private func saveSettings(){
        preferences?.set(["length":showLength,"effects":effects,"difficulty":difficulty.rawValue,
                          "season":seasonChoice.rawValue] as [String:Any],forKey:"survivalSettings")
    }
    var settingsOpen=false
    var showLength=false {didSet {saveSettings()}}
    var effects=true {didSet {saveSettings()}}
    var difficulty=Difficulty.medium {
        didSet {spawn *= difficulty.delay/oldValue.delay;saveSettings()}
    }
    var answerDisplay:String {
        let typed=answer.uppercased()
        guard showLength else{return typed+"_"}
        return typed+String(repeating:"_",count:max(0,word.text.count-answer.count))
    }
    var spawnInterval:Float {max(Tuning.Enemies.minimumInterval,Tuning.Enemies.initialInterval*pow(0.5,time/Tuning.Enemies.intervalHalfLife))*difficulty.delay*(assisted ? 2:1)}
    var zombieLimit:Int {min(difficulty.cap,Tuning.Enemies.startingLimit+Int(time/(Tuning.Enemies.limitGrowthTime*difficulty.delay)))}
    var zombieSpeed:Float {min(Tuning.Enemies.maxSpeed,Tuning.Enemies.initialSpeed+time/Tuning.Enemies.secondsPerSpeedIncrease)}
    func equip(_ index:Int){
        guard Weapon.all.indices.contains(index),bag.owns(index),bag.gun != index else{return}
        batStart = -.infinity
        bag.gun=index
        if !bag.canScope {scoped=false}
    }
    func cycleWeapon(_ direction:Int){
        let count=Weapon.all.count
        for step in 1...count {
            let next=(bag.gun+direction*step+count)%count
            if bag.owns(next) {equip(next);return}
        }
    }
    private var npcs=[P]()
    private var living=[(slot:Int,pose:Teammate)]()
    private var showGoUntil:Float=0
    var showingGo:Bool {launchCount==0 && time<showGoUntil}
    private(set) var launchCount=0

    // The title scene and grounded test fixtures only need the world reset.
    func startRun(seed:UInt64=UInt64.random(in:1...UInt64.max),assist:Bool=false){
        start(seed:seed)
        assisted=assist && coop==nil
        spawn=spawnInterval
        launchCount=3
        playSound?(.countdown)
        parachute=true
        jumpHeight=Float(launchCount)*Tuning.Player.descentSpeed
        verticalSpeed = -Tuning.Player.descentSpeed
    }
    func start(seed:UInt64=UInt64.random(in:1...UInt64.max)){
        launchCount=0;showGoUntil=0;assisted=false
        teamSummary=false
        attempts=0;correctAnswers=0;coinsEarned=0;practicing=false
        settingsOpen=false
        wordSessions.removeAll()
        if seasonChoice == .auto {season=Season.current}
        streak=0
        bag=Bag();tab=0;stick = .zero
        answer="";hint=false;retry=false;note=""
        batStart = -.infinity
        world=Island(seed:seed);dog=Companion()
        explosions.removeAll();grenade=nil
        pace=Pace();strideDistance=0;leftFoot=true
        shieldReadyAt=0;flightRemaining=0
        ladder=nil;ride=nil;rideTime=0;parachute=false
        waterMotion=nil;splash=nil
        deathTime=Self.deathDuration
        landingTime=0;ground=0;pierJump=false;jumpHeight=0;verticalSpeed=0
        activeBox=nil;remainingBoxes.removeAll();fallingBox=nil;nextDrop=Self.dropInterval
        scoped=false; cameraPitch=0; pos=P(0,6); yaw=0; hp=Tuning.Player.startingHP; time=0; hurt=0; cooldown=0; spawn=spawnInterval; kills=0
        if Tuning.debugGame {
            bag.guns=(1 << Weapon.catalog.count)-1
            hp=maxHP
        }
        foes.removeAll(); mode = .play; keys.removeAll()
    }
    func target(excluding hits:[Int]=[])->Int? {
        shotTarget(excluding:hits)?.index
    }
    func beginFire(){
        guard launchCount==0,!downed,!swimming,!climbingOut,mode == .play,keys.insert(" ").inserted else{return}
        shoot()
    }
    func shoot(overshoot:Float=0){
        guard launchCount==0 else{return}
        guard !swimming, !climbingOut,ladder==nil,mode == .play,cooldown<=0,!bag.empty else{return}
        let delay = !bag.usingBat && bag.powerUps.contains(.rapidFire) ? weapon.delay/1.2:weapon.delay
        if bag.gun==Weapon.grenadeIndex {
            guard grenade==nil else{return}
            grenade=Grenade(pos:pos,height:feet+1.4,velocity:forward*10)
            cooldown=delay;bag.consumeRound()
            return
        }
        // Only carry time from a cooldown that expired during this frame.
        // Idle time must never accumulate into a burst on the next press.
        cooldown=max(0,delay-overshoot)
        if bag.usingBat {batStart=time-overshoot}
        bag.consumeRound()
        var hits=[Int]()
        for _ in 0..<weapon.targets{
            guard let hit=shotTarget(excluding:hits) else {break}
            hits.append(hit.index)
            damageEnemy(hit.index,hit.headshot ? weapon.damage*2 : weapon.damage)
        }
        if !bag.usingBat || !hits.isEmpty {playSound?(weapon.sound)}
        let previousKills=kills
        for i in hits.sorted(by: >) where foes[i].hp<=0 {
            explosions.append(Explosion(foes.remove(at:i),at:time))
            kills+=1
        }
        if kills>previousKills {playSound?(.burst)}
    }
    // Reserve both ends of an occupied ladder. Elsewhere only bodies sharing
    // vertical space compete for a spot, so different storeys stay independent.
    func zombieSpace(_ point:P,_ height:Float,excluding index:Int?=nil)->Bool {
        let gap=Tuning.Enemies.separation
        for j in foes.indices where j != index {
            let other=foes[j]
            let shaft=other.ladder != nil && height<Tuning.Enemies.bodyHeight
            if !shaft && abs(other.height-height)>=Tuning.Enemies.bodyHeight {continue}
            // Leave the ladder landing free for the first zombie in line.
            if let i=index {
                let goal=foes[i].focus
                let access=goal?.sewerAccess ?? sewerAccess
                if foes[i].underground != (goal?.underground ?? underground),
                   length_squared(point-access)<gap*gap,
                   length_squared(other.pos-access)<gap*gap {return false}
            }
            let distance=length_squared(other.pos-point)
            if distance>=gap*gap {continue}
            // Let an already overlapping pair separate without pushing either through a wall.
            if let i=index, height==foes[i].height,
               distance>length_squared(other.pos-foes[i].pos) {continue}
            return false
        }
        return true
    }

    func moveZombie(_ i:Int,by delta:P){
        let count=max(1,Int(ceil(length(delta)/0.2)))
        let step=delta/Float(count)
        for _ in 0..<count {
            let z=foes[i]
            func attempt(_ motion:P)->Bool {
                let next=z.underground ? (Sewer.walk(z.pos,motion),z.height) :
                    walk(z.pos,motion,z.height,avoidingFurniture:true,pushing:true)
                // Attack recoil should not push a zombie off the back of the stands.
                if z.recoil>0 && z.height-next.1>Stadium.rowRise+0.001 && Stadium.terrace(z.pos)>0 {return false}
                guard next.0 != z.pos,zombieSpace(next.0,next.1,excluding:i) else{return false}
                if !z.underground && !world.bumpFurniture(next.0,from:z.pos,height:next.1,foes:foes,time:time,
                                                         pusher:i,player:abs(feet-next.1)<1 ? pos:nil) {
                    foes[i].detourUntil=time+2
                    return false
                }
                foes[i].pos=next.0
                foes[i].height=next.1
                return true
            }
            if attempt(step) {continue}
            if z.recoil>0 {break}
            let side=P(-step.y,step.x)
            if !attempt(side) && !attempt(-side) {break}
        }
    }

    func tick(_ dt:Float){
        if coop?.reconnecting==true || coop?.boxOwner != nil || coop?.shopping==true {return}
        if mode == .spell {coop?.tickCountdown(dt);return}
        if showingDeath {
            deathTime=min(Self.deathDuration,deathTime+dt)
            return
        }
        guard mode == .play || (coop?.running == true && [.shop,.map,.review,.result].contains(mode)) else{return}
        func held(_ s:String)->Float {keys.contains(s) ? 1:0}
        aimVertical((held("i")-held("k"))*dt*Tuning.Player.turnSpeed)
        yaw+=(held("e")-held("q"))*dt*Tuning.Player.turnSpeed*sensitivity
        let longitudinal=max(held("up"),held("w"))-max(held("down"),held("s"))
        let lateral=max(held("right"),held("d"))-max(held("left"),held("a"))
        let v=forward*(longitudinal+stick.y)+right*(lateral+stick.x)
        if launchCount>0 {
            // Steer through the opening drop. Only actual contact starts survival.
            advancePlayer(v/max(1,length(v))*dt*movementSpeed,dt)
            coop?.update(dt,self)
            if !parachute {
                launchCount=0
                showGoUntil=time+0.65
                playSound?(.go)
            } else {
                let remaining=max(1,Int(ceil(jumpHeight/Tuning.Player.descentSpeed-0.0001)))
                if remaining<launchCount {launchCount=remaining;playSound?(.countdown)}
            }
            return
        }
        if downed {deathTime=min(Self.deathDuration,deathTime+dt)}
        coop?.update(dt,self)
        let wasCooling=cooldown>0
        let previousTime=time
        time+=coop?.clockStep(dt) ?? dt; hurt-=dt; cooldown-=dt; spawn-=dt
        carryLiftPassengers()
        updateDrops()
        advanceGrenade(dt)
        let cutoff=time-Explosion.lifetime
        explosions.removeAll{$0.start<=cutoff}
        let before=pos
        let riding=ride != nil
        let speed=movementSpeed
        advancePlayer(v/max(1,length(v))*dt*speed,dt)
        updateDog(dt)
        world.wander(dt,player:underground || feet>=2 ? nil:pos)
        npcs.removeAll(keepingCapacity:true)
        for z in foes where !z.underground && z.height<CityCar.roofHeight {npcs.append(z.pos)}
        for guide in world.guides {npcs.append(guide.pos)}
        if dog.height<CityCar.roofHeight {
            let (p,f)=dog.pose(time)
            npcs+=Companion.footprint(p,f)
        }
        let red=Self.signalLights(at:time).contains(0)
        for i in world.traffic.indices {
            world.traffic[i].advance(dt,player:pos,feet:underground ? .infinity:feet,npcs:npcs,red:red)
        }
        if !riding && !swimming && !climbingOut && jumpHeight==0 && pos != before {
            pace.advance(dt)
            strideDistance+=length(pos-before)
            if strideDistance>=1.45 {
                strideDistance-=1.45
                playSound?(leftFoot ? .leftStep:.rightStep)
                leftFoot.toggle()
            }
        } else {
            strideDistance=0
            if riding || swimming || parachute || v == .zero || before==pos {pace.movingTime=0}
        }
        if keys.contains(" "){shoot(overshoot:wasCooling ? max(0,-cooldown):0)}
        // All routing, including indoor and tunnel routes, uses a living player.
        living.removeAll(keepingCapacity:true)
        if !guest {
            if !downed {living.append((0,Teammate(self)))}
            if let team=coop {
                for (id,pose) in team.teammates where team.fallen[team.slot(id)]==nil {
                    living.append((team.slot(id),pose))
                }
            }
            living.sort{$0.slot<$1.slot}
        }
        // Delay only the opening zombie. Later waves keep their existing schedule.
        let opening=Tuning.Enemies.firstSpawnTime
        if let first=living.first,previousTime<opening && time>=opening && foes.isEmpty && kills==0 {
            let start=P(0,-14)
            let point=length(first.pose.pos-start)<4 ? P(0,-22):start
            foes.append(Zombie(point,spawnedAt:opening))
        }
        if spawn<=0,let centre=living.randomElement()?.pose {
            let player=centre.surfaceGoal
            foes.removeAll { z in !z.underground && living.allSatisfy{length(z.pos-$0.pose.surfaceGoal)>56} }
            spawn=spawnInterval
            if foes.count<zombieLimit {
                for _ in 0..<30 {
                    let a=Float.random(in:0...6.28), p=player+P(sin(a),cos(a))*19
                    if centre.underground && !Sewer.contains(p) {continue}
                    if !world.inRiver(p) && !world.onBridge(p) && zombieSpace(p,0) && world.house(p)==nil && !world.blocked(p,0.6) && !world.traffic.contains(where:{$0.overlaps(p)}) {foes.append(Zombie(p,spawnedAt:time));break}
                }
            }
        }
        searchedThisTick=false
        for i in foes.indices {
            if immobilized(foes[i]) || foes[i].emergence(time)<1 {continue}
            if guest {
                let z=foes[i]
                if !downed && z.focusSlot==coop?.player && hurt<=0 && ladder==nil && z.underground==underground && abs(z.height-feet)<1.35 &&
                    length(z.pos-pos)<Tuning.Enemies.attackRange &&
                    (underground ? Sewer.clear(pos,z.pos):world.meleeClear(pos,z.pos,ground)) {
                    takeHit()
                    if hp==0 {return}
                }
                continue
            }
            let current=foes[i]
            guard let chosen=living.min(by:{$0.pose.distanceSquared(to:current)<$1.pose.distanceSquared(to:current)}) else{
                foes[i].focus=nil;foes[i].focusSlot=nil
                continue
            }
            if let old=current.focusSlot,old != chosen.slot {
                foes[i].navigation=ChaseRoute()
                foes[i].recoil=0
                foes[i].detourUntil=0
            }
            let goal=chosen.pose
            foes[i].focusSlot=chosen.slot;foes[i].focus=goal
            let pos=goal.pos,feet=goal.feet,ground=goal.ground
            let underground=goal.underground,sewerAccess=goal.sewerAccess
            foes[i].recoil=max(0,foes[i].recoil-dt)
            if var trip=foes[i].ladder {
                foes[i].height=trip.advance(dt)
                foes[i].ladder=trip.finished ? nil:trip
                continue
            }
            let below=foes[i].underground
            if !below {
                var climber=foes[i]
                if advanceClimb(&climber,zombieSpeed*dt,toward:goal) {
                    if zombieSpace(climber.pos,climber.height,excluding:i) {foes[i]=climber}
                    continue
                }
            }
            if below != underground && (below || foes[i].height==0) && length(foes[i].pos-sewerAccess)<0.65 {
                guard zombieSpace(sewerAccess,0,excluding:i),
                      zombieSpace(sewerAccess,Sewer.floor,excluding:i) else{continue}
                foes[i].pos=sewerAccess
                foes[i].navigation=ChaseRoute()
                foes[i].ladder=LadderTrip(descending:!below)
                continue
            }
            let d=pos-foes[i].pos, r=length(d)
            let closeInHeight=below==underground && !goal.climbing && abs(foes[i].height-feet)<1.35
            let inReach=r<Tuning.Enemies.attackRange && closeInHeight &&
                (below ? Sewer.clear(pos,foes[i].pos):world.meleeClear(pos,foes[i].pos,ground))
            let gate=inReach && !below && (world.house(pos)?.liftBlocks(from:pos,height:feet+1.2,
                to:foes[i].pos,height:foes[i].height+1.2,time:time) ?? false)
            if chosen.slot==0 && inReach && !gate && hurt<=0 {
                foes[i].recoil=Tuning.Enemies.recoilTime
                takeHit()
                if hp==0 {return}
            }
            if r>1 || !inReach || gate || foes[i].recoil>0 {
                let zombie=foes[i]
                let recoil=zombie.recoil>0
                let target:P
                if below {
                    target=underground ? tunnelRoutes.waypoint(from:zombie.pos,to:pos) : accessRoutes.waypoint(from:zombie.pos,to:sewerAccess)
                } else if underground && Sewer.contains(zombie.pos) && zombie.height==0 {
                    target=accessRoutes.waypoint(from:zombie.pos,to:sewerAccess)
                } else {
                    target=pursuit(zombie,pushing:time>=zombie.detourUntil,toward:goal)
                }
                let waypoint=recoil ? target:chaseWaypoint(i,toward:target)
                let path=recoil ? -d:waypoint-zombie.pos
                let distance=length(path)
                let speed=zombieSpeed*(world.water(zombie.pos,height:zombie.height) ? 0.65:1)
                let travel=recoil ? 6*dt:min(distance,speed*dt)
                let step=path/max(0.01,distance)*travel
                moveZombie(i,by:step)
            }
        }
    }
    func takeHit(){
        if Tuning.debugGame {return}
        hurt=Tuning.Enemies.damageCooldown
        if bag.powerUps.contains(.shield) && time>=shieldReadyAt {
            shieldReadyAt=time+12
            return
        }
        hp=max(0,hp-Tuning.Enemies.damage)
        guard hp==0 else{return}
        if let team=coop {
            if let box=activeBox {remainingBoxes.insert(box);activeBox=nil;team.controls?.stopVoice()}
            keys.removeAll();stick = .zero;scoped=false;mode = .play;deathTime=0
            team.request(.death);return
        }
        mode = .dead; deathTime=0; keys.removeAll()
        shortRuns=time<60 ? shortRuns+1:0
        recordTime(Int(time),defaults:testing ? nil : .standard)
    }
    func skipWord()->Bool {
        guard mode == .spell else{return false}
        streak=0
        nextWord()
        return true
    }
    func nextWord(){
        let list=progress.list
        word=wordSessions[list,default:WordSession()].draw(from:list.words)
        retry=false;answer="";hint=false;note=""
    }
    var retryLabel:String {"Try again for "+String(Tuning.Spelling.retry)+(Tuning.Spelling.retry==1 ? " coin":" coins")}
    var reward:Int {retry ? Tuning.Spelling.retry:word.grade == .easy ? Tuning.Spelling.easy:word.grade == .medium ? Tuning.Spelling.medium:Tuning.Spelling.hard}
    func check(){
        guard !answer.isEmpty else{return}
        recordAnswer()
        if answer==word.text {
            if practicing {
                nextWord();note="Correct!   "+accuracy
                return
            }
            streak+=1
            let bonus=streak==Tuning.Spelling.streakLength
            if bonus {streak=0}
            let n=reward
            earn(n+(bonus ? Tuning.Spelling.bonus:0))
            if coop?.lastSpellingWord != true {nextWord()}
            note=bonus ? "\(Tuning.Spelling.streakLength) in a row!   +\(n) earned   +\(Tuning.Spelling.bonus) bonus coins!" : "+\(n) \(n==1 ? "coin":"coins")!  Next word"
        } else {
            streak=0;retry=true;hint=true;answer="";note="Try again  •  "+word.text.uppercased()
        }
    }
    func healAmount(_ i:Int)->Int {min(Tuning.Player.healthPacks[i].hp,maxHP-hp)}
    var rows:[String] {
        if tab==0 {
            return Tuning.Player.healthPacks.enumerated().map { i,pack in
                let gain=healAmount(i)
                let effect=gain==0 ? "Full health":gain<pack.hp ? "+\(gain) of \(pack.hp) HP":"+\(gain) HP"
                return "\(pack.name)    •    \(effect)    •    \(pack.cost) coins"
            }
        }
        if tab==1 {return Weapon.catalog.map{$0.name}}
        return PowerUp.allCases.map{$0.info.name}
    }
    func buy(_ i:Int){
        guard rows.indices.contains(i) else{return}
        func pay(_ n:Int)->Bool {
            if bag.spendingBalance<n {note=coop?.shopping==true ? "Not enough coins":"Press T to earn more coins";return false}
            bag.spend(n);note="Done!";return true
        }
        if tab==0 {
            if hp>=maxHP {note="Already healthy";return}
            if pay(Tuning.Player.healthPacks[i].cost){hp+=healAmount(i);note="Health now \(hp) / \(maxHP) HP"}
        } else if tab==1 {
            if Tuning.debugGame {note="Unlimited ammo";return}
            guard bag.owns(i) else{note="Unlock this weapon in a mystery box";return}
            let item=Weapon.catalog[i]
            if pay(item.price){
                bag.refill(i)
                note="+\(item.pack) "+item.name+(i==Weapon.grenadeIndex ? "":" rounds")
            }
        } else {
            let item=PowerUp.allCases[i]
            guard !bag.powerUps.contains(item) else{note="Already active";return}
            guard pay(item.info.price) else{return}
            bag.powerUps.insert(item)
            note=item.info.name+" active • "+item.info.detail
        }
    }
}

enum Season:String,CaseIterable {
    case auto="Auto",spring="Spring",summer="Summer",autumn="Autumn",winter="Winter"
    var action:String {"season-"+rawValue}
    func title(_ game:Game)->String {self == .auto && game.seasonChoice == .auto ? "Auto · "+game.season.rawValue:rawValue}
    static func calendarSeason(month:Int, southern:Bool)->Season {
        let index=((month%12)/3+(southern ? 2:0))%4
        return [Season.winter,.spring,.summer,.autumn][index]
    }
    static var current:Season {
        var calendar=Calendar(identifier:.gregorian)
        calendar.timeZone = .current
        let month=calendar.component(.month,from:Date())
        // Use the device region as a hemisphere estimate without requesting location.
        let south:Set<String>=["AO","AQ","AR","AU","BO","BR","BW","BI","CL","CD","CG","KM","FJ","FK","PF","TF","ID","LS","MG","MW","MU","YT","MZ","NA","NC","NZ","PG","PY","PE","RE","RW","WS","SC","SB","ZA","GS","SZ","TZ","TL","TO","TV","UY","VU","ZM","ZW"]
        let region=(Locale.current as NSLocale).object(forKey:.countryCode) as? String ?? ""
        return calendarSeason(month:month,southern:south.contains(region))
    }
}

// Keep the local detour separate from the stair, bridge and sewer route planners.
struct ChaseRoute {
    var steps=[P]()
    var destination=P.zero,checkpoint=P.zero,aim=P.zero
    var checkAt:Float=0,retryAt:Float=0,height:Float=0
}

extension Game {
    func chaseWaypoint(_ i:Int,toward target:P)->P {
        let z=foes[i]
        var route=z.navigation
        defer {foes[i].navigation=route}
        if route.height != z.height || length(target-route.destination)>3 {
            route=ChaseRoute()
            route.height=z.height
            route.destination=target
        }
        while let next=route.steps.last,length(next-z.pos)<0.06 {
            route.steps.removeLast()
            route.checkAt=0
        }
        if time>=route.checkAt {
            // Measure net progress so oscillating against a corner counts as blocked.
            let gain=length(route.checkpoint-route.aim)-length(z.pos-route.aim)
            if route.checkAt>0 && gain<0.16 && time>=route.retryAt {
                // Leave the checkpoint due so the next blocked pursuer gets
                // the following frame rather than searching with the whole crowd.
                if searchedThisTick {return route.steps.last ?? target}
                searchedThisTick=true
                route.steps=alternateRoute(i,to:target)
                route.destination=target
                route.retryAt=time+1
            }
            route.checkpoint=z.pos
            route.aim=route.steps.last ?? target
            route.checkAt=time+0.55
        }
        return route.steps.last ?? target
    }

    // Breadth-first search on the current floor. Probe with ordinary collision
    // rules without moving furniture or actors. Actual movement rechecks each step.
    func alternateRoute(_ i:Int,to target:P)->[P] {
        let z=foes[i]
        func reachable(_ a:P,_ b:P)->Bool {
            let count=max(1,Int(ceil(length(b-a)/0.21)))
            var p=a
            for j in 1...count {
                let q=a+(b-a)*(Float(j)/Float(count))
                guard zombieSpace(q,z.height,excluding:i) else{return false}
                if z.underground {
                    if !Sewer.fits(q,0.55) {return false}
                } else {
                    let (end,h)=walk(p,q-p,z.height,avoidingFurniture:true)
                    if h != z.height || length_squared(end-q)>0.000001 {return false}
                }
                p=q
            }
            return true
        }
        if reachable(z.pos,target) {return []}
        var queue=[P.zero],parent=[P.zero:P.zero]
        var head=0,best=P.zero,remaining=length(target-z.pos)
        let axes=[P(1,0),P(-1,0),P(0,1),P(0,-1)]
        search: while head<queue.count && head<800 {
            let cell=queue[head],p=z.pos+cell*0.6
            head+=1
            for axis in axes {
                let next=cell+axis
                if parent[next] != nil {continue}
                let q=z.pos+next*0.6
                guard reachable(p,q) else{continue}
                parent[next]=cell
                queue.append(next)
                let distance=length(target-q)
                if distance<remaining {
                    best=next;remaining=distance
                    if distance<0.45 || reachable(q,target) {break search}
                    // A player surrounded by other zombies can still be attacked
                    // from a free position just outside their footprint.
                    if target==pos && distance<Tuning.Enemies.attackRange &&
                        (z.underground ? Sewer.clear(q,pos):world.meleeClear(q,pos,z.height)) {break search}
                }
            }
        }
        var steps=[P]()
        while best != .zero {
            steps.append(z.pos+best*0.6)
            best=parent[best]!
        }
        return steps
    }
}
