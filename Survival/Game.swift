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
    var coins=0, guns=1 | (1<<Weapon.grenadeIndex), suits=1, gun=0, suit=0
    private(set) var rounds=Weapon.catalog.map{$0.initial}
    func owns(_ i:Int)->Bool {guns & (1<<i) != 0}
    mutating func refill(_ i:Int){rounds[i]+=Weapon.catalog[i].pack}
    var ammo:Int {
        get {rounds[gun]}
        set {rounds[gun]=newValue}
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
    var streets=Set<P>()
    var villages=[P]()
    var guides=[Guide]()
    var obstacles=[CameraObstacle]()
    var walls=[(P,Float)]()
    var lines=[ZipLine]()
    var buildings=[Building]()
    var traffic=[CityCar]()
    var bearTrail:(P,P)?
    var birdRoutes=[BirdRoute]()
    var furniture=[Furnishing]()
    init(seed:UInt64=UInt64.random(in:1...UInt64.max)){
        self.seed=seed
        var rng=IslandRandom(state:seed)
        phase=P(rng.between(0,6.28),rng.between(0,6.28))
        generate(&rng)
        obstacles=blocks.map(CameraObstacle.init).filter{$0.top>0.92}
        // Thin cables should not push the camera into first person on a ride.
        connectRoofs()
    }
    func blocked(_ p:P,_ pad:Float,_ height:Float=0)->Bool {
        riverBarrier(p,pad:pad) || solidObstacle(p,pad,height)
    }
    func solidObstacle(_ p:P,_ pad:Float,_ height:Float)->Bool {
        if length_squared(p)>96*96 && length(p)>shore(p) && !(abs(p.x)<1.7 && p.y>111 && p.y<124.3) {return true}
        if let b=house(p,margin:pad),b.solid(p,pad,height) {return true}
        return walls.contains { abs(p.x-$0.0.x)<$0.1+pad && abs(p.y-$0.0.y)<$0.1+pad }
    }
    func clear(_ a:P,_ b:P,_ height:Float=0)->Bool {
        let steps=Int(length(b-a)*3)+1
        for i in 1..<steps where solidObstacle(a+(b-a)*Float(i)/Float(steps),0.1,height){return false}
        return true
    }
}
enum Mode {case intro,play,pause,spell,shop,dead,mystery,result,review}
struct Zombie {
    static let maxHP=Tuning.Enemies.hp
    var pos:P
    var climb:(building:Building,normal:P)?
    var hp=Zombie.maxHP
    var height:Float=0, recoil:Float=0
    func facing(_ target:P)->Float {
        let direction=climb.map { -$0.normal } ?? (target-pos)
        return atan2(direction.x,-direction.y)
    }
    init(_ p:P){pos=p}
}
func smoothProgress(_ value:Float)->Float {
    let t=min(1,max(0,value))
    return t*t*(3-2*t)
}

struct Pace {
    var elapsed:Float=0, movingTime:Float=0
    var speed:Float {
        let ramp=elapsed<Tuning.Player.sprintDuration ? smoothProgress(elapsed/Tuning.Player.accelerationTime):1-smoothProgress((elapsed-Tuning.Player.sprintDuration)/Tuning.Player.accelerationTime)
        return Tuning.Player.walkSpeed+Tuning.Player.sprintBoost*min(ramp,smoothProgress(movingTime/Tuning.Player.accelerationTime))
    }
    mutating func advance(_ dt:Float){
        elapsed=(elapsed+dt).truncatingRemainder(dividingBy:Tuning.Player.paceCycle)
        movingTime=min(Tuning.Player.accelerationTime,movingTime+dt)
    }
}

struct Guide {
    let pos:P, color:Int, tip:String
}

class Game {
    var nearbyGuide:Guide? {
        guard feet<2, !scoped else{return nil}
        return world.guides.first{length(pos-$0.pos)<3.2}
    }
    var weapon:Weapon {Weapon.catalog[bag.gun]}
    var sniper:Bool {bag.gun==5}
    var dog=Companion()
    lazy var world=Island()
    var seasonChoice=Season.auto {
        didSet {season=seasonChoice == .auto ? Season.current:seasonChoice;saveSettings()}
    }
    private(set) var season=Season.current
    var streak=0
    var streakLabel:String {"Streak \(streak)/\(Tuning.Spelling.streakLength)   •   +\(Tuning.Spelling.bonus) bonus coins"}
    var bag=Bag(), mode=Mode.intro, keys=Set<String>()
    let maxHP=Tuning.Player.maxHP
    var pos=P(0,6), yaw:Float=0, hp=Tuning.Player.startingHP, time:Float=0, hurt:Float=0, cooldown:Float=0, spawn:Float=0
    var pace=Pace()
    var boardingScope:Float?
    var boardingOrigin=P.zero, boardingTurn:Float=0
    var ride:ZipLine?, rideTime:Float=0, parachute=false
    var landingTime:Float=0
    var ground:Float=0, jumpHeight:Float=0, verticalSpeed:Float=0
    var explosions=[Explosion]()
    var grenade:Grenade?
    var foes=[Zombie](), kills=0, tab=0
    var word=builtInWords[0], answer="", note="", hint=false
    var retry=false
    var stick=P.zero
    var scoped=false {didSet {if !scoped {scopePitch=0}}}
    var scopePitch:Float=0
    private(set) var cameraPitch:Float=0
    func levelView(){if scoped {scopePitch=0} else {cameraPitch=0}}
    var scopeEye:Float {feet+1.2}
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
    var spawnInterval:Float {max(Tuning.Enemies.minimumInterval,Tuning.Enemies.initialInterval*pow(0.5,time/Tuning.Enemies.intervalHalfLife))*difficulty.delay}
    var zombieLimit:Int {min(difficulty.cap,Tuning.Enemies.startingLimit+Int(time/(Tuning.Enemies.limitGrowthTime*difficulty.delay)))}
    var zombieSpeed:Float {min(Tuning.Enemies.maxSpeed,Tuning.Enemies.initialSpeed+time/Tuning.Enemies.secondsPerSpeedIncrease)}
    func equip(_ index:Int){
        guard Weapon.catalog.indices.contains(index),bag.guns & (1<<index) != 0,bag.gun != index else{return}
        bag.gun=index
        if index==Weapon.grenadeIndex {scoped=false}
    }
    func cycleWeapon(_ direction:Int){
        let count=Weapon.catalog.count
        for step in 1...count {
            let next=(bag.gun+direction*step+count)%count
            if bag.guns & (1<<next) != 0 {equip(next);return}
        }
    }
    func start(){
        settingsOpen=false
        if seasonChoice == .auto {season=Season.current}
        streak=0
        bag=Bag();tab=0;stick = .zero
        answer="";hint=false;retry=false;note=""
        world=Island();dog=Companion()
        explosions.removeAll();grenade=nil
        pace=Pace();strideDistance=0;leftFoot=true
        ride=nil;rideTime=0;parachute=false
        landingTime=0;ground=0;jumpHeight=0;verticalSpeed=0
        activeBox=nil;remainingBoxes.removeAll();fallingBox=nil;nextDrop=Self.dropInterval
        scoped=false; cameraPitch=0; pos=P(0,6); yaw=0; hp=Tuning.Player.startingHP; time=0; hurt=0; cooldown=0; spawn=spawnInterval; kills=0
        foes=[Zombie(P(0,-14))]; mode = .play; keys.removeAll()
    }
    func target(excluding hits:[Int]=[])->Int? {
        if bag.gun==Weapon.grenadeIndex {return nil}
        if scoped {return scopeTarget(excluding:hits)}
        var best=weapon.range, index:Int?
        for (i,zombie) in foes.enumerated() where !hits.contains(i){
            let p=zombie.pos, d=p-pos, r=length(d)
            guard r<=best && abs(zombie.height-feet)<2.1 else {continue}
            let ahead=dot(d,forward)
            guard ahead>0 else {continue}
            // Horizontal aim is manual. Only spread weapons widen the hit zone.
            let halfWidth:Float
            if bag.gun==4 {halfWidth=0.4+ahead*0.18}
            else if !hits.isEmpty {halfWidth=0.4+ahead*0.12}
            else {halfWidth=0.42+min(0.35,ahead*0.025)}
            if abs(dot(d,right))<=halfWidth && world.clear(pos,p,min(ground,zombie.height)){best=r;index=i}
        }
        return index
    }
    func shoot(){
        guard cooldown<=0 && bag.ammo>0 else{return}
        if bag.gun==Weapon.grenadeIndex {
            guard mode == .play,grenade==nil else{return}
            grenade=Grenade(pos:pos,height:feet+1.4,velocity:forward*10)
            cooldown=weapon.delay;bag.ammo-=1
            return
        }
        cooldown=weapon.delay; bag.ammo-=1;playSound?(weapon.sound)
        var hits=[Int]()
        for _ in 0..<weapon.targets{
            guard let i=target(excluding:hits) else {break}
            hits.append(i)
            foes[i].hp-=weapon.damage
        }
        let previousKills=kills
        for i in hits.sorted(by: >) where foes[i].hp<=0 {
            explosions.append(Explosion(foes.remove(at:i),at:time))
            kills+=1
        }
        if kills>previousKills {playSound?(.burst)}
    }
    func tick(_ dt:Float){
        guard mode == .play else{return}
        time+=dt; hurt-=dt; cooldown-=dt; spawn-=dt
        updateDrops()
        advanceGrenade(dt)
        let cutoff=time-Explosion.lifetime
        explosions.removeAll{$0.start<=cutoff}
        func held(_ s:String)->Float {keys.contains(s) ? 1:0}
        aimVertical((held("i")-held("k"))*dt*Tuning.Player.turnSpeed)
        yaw+=(held("e")-held("q"))*dt*Tuning.Player.turnSpeed*sensitivity
        let longitudinal=max(held("up"),held("w"))-max(held("down"),held("s"))
        let lateral=max(held("right"),held("d"))-max(held("left"),held("a"))
        let v=forward*(longitudinal+stick.y)+right*(lateral+stick.x)
        let before=pos
        let riding=ride != nil
        let speed=parachute ? 5:pace.speed
        advancePlayer(v/max(1,length(v))*dt*speed,dt)
        updateDog(dt)
        for i in world.traffic.indices {world.traffic[i].advance(dt,player:pos,feet:feet)}
        if !riding && jumpHeight<0.5 && pos != before {world.bumpFurniture(pos,from:before,height:ground,foes:foes)}
        if !riding && jumpHeight==0 && pos != before {
            pace.advance(dt)
            strideDistance+=length(pos-before)
            if strideDistance>=1.45 {
                strideDistance-=1.45
                playSound?(leftFoot ? .leftStep:.rightStep)
                leftFoot.toggle()
            }
        } else {
            strideDistance=0
            if riding || parachute || v == .zero || before==pos {pace.movingTime=0}
        }
        if keys.contains(" "){shoot()}
        if spawn<=0 {
            let player=pos
            foes.removeAll { length($0.pos-player)>56 }
            spawn=spawnInterval
            if foes.count<zombieLimit {
                for _ in 0..<30 {
                    let a=Float.random(in:0...6.28), p=pos+P(sin(a),cos(a))*19
                    if world.house(p)==nil && !world.blocked(p,0.6){foes.append(Zombie(p));break}
                }
            }
        }
        for i in foes.indices {
            foes[i].recoil=max(0,foes[i].recoil-dt)
            if advanceClimb(&foes[i],zombieSpeed*dt) {continue}
            let d=pos-foes[i].pos, r=length(d)
            let closeInHeight=abs(foes[i].height-feet)<1.35
            if r<Tuning.Enemies.attackRange && closeInHeight && hurt<=0 && world.clear(pos,foes[i].pos,ground){
                hp=max(0,hp-Tuning.Enemies.damage);hurt=Tuning.Enemies.damageCooldown;foes[i].recoil=Tuning.Enemies.recoilTime
                if hp==0 {
                    mode = .dead; keys.removeAll()
                    recordTime(Int(time),defaults:testing ? nil : .standard)
                    return
                }
            }
            if r>1 || !closeInHeight || foes[i].recoil>0 {
                var zombie=foes[i]
                let recoil=zombie.recoil>0
                let path=recoil ? -d:pursuit(zombie)-zombie.pos
                let distance=length(path)
                let travel=recoil ? 6*dt:min(distance,zombieSpeed*dt)
                let step=path/max(0.01,distance)*travel
                var next=walk(zombie.pos,step,zombie.height,avoidingFurniture:true)
                if next.0==zombie.pos {next=walk(zombie.pos,P(-step.y,step.x),zombie.height,avoidingFurniture:true)}
                (zombie.pos,zombie.height)=next
                foes[i]=zombie
            }
        }
    }
    func skipWord()->Bool {
        guard mode == .spell else{return false}
        streak=0
        nextWord()
        return true
    }
    func nextWord(){
        var w=word
        while w.text==word.text {w=progress.list.words.randomElement()!}
        word=w;retry=false;answer="";hint=false;note=""
    }
    var retryLabel:String {"Try again for "+String(Tuning.Spelling.retry)+(Tuning.Spelling.retry==1 ? " coin":" coins")}
    var reward:Int {retry ? Tuning.Spelling.retry:word.grade == .easy ? Tuning.Spelling.easy:word.grade == .medium ? Tuning.Spelling.medium:Tuning.Spelling.hard}
    func check(){
        guard !answer.isEmpty else{return}
        recordAnswer()
        if answer==word.text {
            streak+=1
            let bonus=streak==Tuning.Spelling.streakLength
            if bonus {streak=0}
            let n=reward
            bag.coins+=n+(bonus ? Tuning.Spelling.bonus:0)
            nextWord()
            note=bonus ? "\(Tuning.Spelling.streakLength) in a row!   +\(n) earned   +\(Tuning.Spelling.bonus) bonus coins!" : "+\(n) \(n==1 ? "coin":"coins")!  Next word"
        } else {
            streak=0;retry=true;hint=true;answer="";note="Try again  •  "+word.text.uppercased()
        }
    }
    var healAmount:Int {min(Tuning.Player.healAmount,maxHP-hp)}
    var rows:[String] {
        if tab==0 {return [hp>=maxHP ? "Full health":"Restore \(healAmount) HP    •    \(Tuning.Player.healCost) coins"]}
        if tab==1 {return Weapon.catalog.map{$0.name}}
        return Skin.catalog.map{$0.name}
    }
    func buy(_ i:Int){
        guard rows.indices.contains(i) else{return}
        func pay(_ n:Int)->Bool {
            if bag.coins<n {note="Press T to earn more coins";return false}
            bag.coins-=n;note="Done!";return true
        }
        if tab==0 {
            if hp>=maxHP {note="Already healthy";return}
            if pay(Tuning.Player.healCost){hp+=healAmount;note="Health now \(hp) / \(maxHP) HP"}
        } else if tab==1 {
            guard bag.owns(i) else{note="Unlock this weapon in a mystery box";return}
            let item=Weapon.catalog[i]
            if pay(item.price){
                bag.refill(i)
                note="+\(item.pack) "+item.name+(i==Weapon.grenadeIndex ? "":" rounds")
            }
        } else if pay(bag.suits & (1<<i) == 0 ? Skin.catalog[i].price:0){bag.suits |= 1<<i;bag.suit=i}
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
