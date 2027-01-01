import Foundation
import Network
import simd

// The host owns the companion. Only broadcast its pose, never its path history.
struct DogFrame:Codable {
    let gaitPhase:Float?
    let pos:P,heading:P,height:Float,moving:Bool,following:Bool,target:UUID?
    init(_ dog:Companion,time:Float){
        gaitPhase=dog.gaitPhase
        (pos,heading)=dog.pose(time)
        height=dog.height;moving=dog.moving;following=dog.following;target=dog.heldZombie
    }
    func apply(to dog:inout Companion){
        dog.gaitPhase=gaitPhase ?? 0
        dog.position=pos;dog.heading=heading;dog.height=height;dog.moving=moving
        dog.state=following ? .following:.waiting
        dog.heldZombie=target
    }
}

struct Teammate:Codable {
    var companion:DogFrame?
    let batPhase:Float?
    let pos:P, feet:Float, yaw:Float, underground:Bool
    let gun:Int, suit:Int, cooldown:Float, firing:Bool, scoped:Bool, swimming:Bool
    let ground:Float, sewerAccess:P, riding:Bool, climbing:Bool
    // Retain the old suit field so older clients can display a single canopy.
    private let upgrades:Set<PowerUp>?
    var powerUps:Set<PowerUp> {upgrades ?? Set(PowerUp.allCases.filter{$0.rawValue==suit})}
    let boosterThrust:Float?
    let parachute:Bool? // Older peers omit this field.
    init(_ g:Game){
        batPhase=g.bag.usingBat ? g.batPhase:nil
        boosterThrust=g.boosterThrust
        upgrades=g.bag.powerUps
        parachute=g.parachute
        gun=g.bag.gun;suit=g.bag.powerUps.canopy.rawValue;cooldown=g.cooldown
        firing=g.keys.contains(" ");scoped=g.scoped;swimming=g.swimming
        pos=g.pos;feet=g.feet;yaw=g.yaw;underground=g.underground
        ground=g.ground;sewerAccess=g.sewerAccess;riding=g.ride != nil;climbing=g.ladder != nil
    }
    var valid:Bool {
        Weapon.all.indices.contains(gun) && PowerUp(rawValue:suit) != nil &&
        length(pos)<1000 && abs(feet)<500 && yaw.isFinite && abs(ground)<500 && Sewer.covers.contains(sewerAccess)
    }
    var surfaceGoal:P {underground ? sewerAccess:pos}
    func distanceSquared(to z:Zombie)->Float {
        let dy=feet-z.height
        return length_squared(pos-z.pos)+dy*dy
    }
}

struct EnemyFrame:Codable {
    let id:UUID, pos:P, height:Float, hp:Int, born:Float
    let focus:P?, slot:Int?, stunnedUntil:Float?
    init(_ z:Zombie){stunnedUntil=z.stunnedUntil;focus=z.focus?.pos;slot=z.focusSlot;id=z.id;pos=z.pos;height=z.height;hp=z.hp;born=z.spawnedAt}
}

enum CoopMessage:Codable {
    case hello, lobby(Int), start(UInt64,Int), pause(Bool), spell, round(Int), done(Int), resume(Int)
    case boxRequest(UUID), boxStart(UUID,Int), boxDone(UUID), boxEnd(UUID)
    case health(Int), roster([Int:Int])
    case fallen([Int:UUID]), revive(UUID,Int), revived(UUID,Int), denied(UUID), wipe
    case move(Teammate), frame(Float,Int,[Int:Teammate],[EnemyFrame]), hit(UUID,Int), death
}

// All transport callbacks and gameplay transitions run on the main queue.
// Player zero is the host. Only the host starts rounds or releases the group.
final class Coop {
    weak var controls:GameControls?
    let host:Bool
    var player=0, count=1
    static let colours=[0x54edbd,0x62c8ff,0xffd05a,0xff8dca]
    func colour(_ slot:Int)->Int {Self.colours.indices.contains(slot) ? Self.colours[slot]:0xffffff}
    private(set) var health=[Int:Int]()
    // Health changes travel reliably, independently of droppable movement frames.
    func healthChanged(_ hp:Int){
        guard running,hp>0,health[player] != hp else{return}
        health[player]=hp
        if host {send(.roster(health))} else {send(.health(hp))}
    }
    var running=false
    var teammates=[Int:Teammate]()
    var slots=[Int:Int]()
    // A unique token per fall prevents duplicate charges and stale revives.
    static let reviveCost=10
    private(set) var fallen=[Int:UUID]() {
        didSet {
            for (slot,token) in fallen where oldValue[slot] != token {fallTime[slot]=0}
            for slot in oldValue.keys where fallen[slot]==nil {fallTime[slot]=nil}
        }
    }
    private(set) var fallTime=[Int:Float]()
    private var pending:UUID?
    var buyingRevive:Bool {pending != nil}
    func slot(_ id:Int)->Int {host ? slots[id] ?? 0:id}
    var reviveTarget:Int? {fallen.keys.filter{$0 != player}.min()}
    var reviveLabel:String? {
        guard let target=reviveTarget,let g=controls?.g else{return nil}
        if buyingRevive {return "Reviving…"}
        let name="P"+String(target+1)
        if g.bag.spendingBalance<Self.reviveCost {return name+" down • Spell for "+String(Self.reviveCost-g.bag.coins)+" more"}
        return "Revive "+name+" • "+String(Self.reviveCost)+" coins"
    }
    func revive(){
        guard let g=controls?.g,g.hp>0,g.mode == .play,!buyingRevive,
              g.bag.spendingBalance>=Self.reviveCost,let target=reviveTarget,let token=fallen[target] else{return}
        pending=token
        request(.revive(token,g.bag.spendingBalance))
    }
    private func applyRevive(_ token:UUID,payer:Int){
        guard let g=controls?.g,let target=fallen.first(where:{$0.value==token})?.key else{return}
        fallen[target]=nil;health[target]=Tuning.Player.startingHP
        if pending==token {
            if player==payer {g.bag.spend(Self.reviveCost)}
            pending=nil
        }
        if player==target {
            g.hp=Tuning.Player.startingHP
            g.hurt=Tuning.Enemies.damageCooldown
        }
    }
    private func publishFalls(){
        if fallen.count==members.count {
            send(.wipe);leave("Team run ended",showSummary:true)
        } else {send(.fallen(fallen))}
    }
    var members:Set<Int>=[0]
    private var finished=Set<Int>()
    private var round=0
    private(set) var spelling=false, completed=0
    private(set) var countdown:Float=0
    private(set) var boxOwner:Int?
    private var boxToken:UUID?
    var boxMessage:String {
        guard let owner=boxOwner,owner != player else{return "Returning to the island…"}
        return "Waiting for P"+String(owner+1)+" to spell one word"
    }
    var lastSpellingWord:Bool {spelling && completed==4}
    private(set) var waiting=false
    var shopping:Bool {spelling && completed==5 && !waiting}
    var progress:String {
        if countdown>0 {return "Team spelling in "+String(Int(ceil(countdown)))+"…"}
        return waiting ? "Done   •   Waiting for teammates…":"Team spelling   •   Word \(completed+1) of 5"}
    private var previous=Mode.play
    private var elapsed:Float=0
    private var clockError:Float=0
    // Correct guest drift gradually without moving the world clock backwards.
    func clockStep(_ dt:Float)->Float {
        let correction=min(dt*0.1,max(-dt*0.1,clockError))
        clockError-=correction
        return dt+correction
    }
    fileprivate var network:LAN?
    var reconnecting:Bool {network?.reconnecting==true}
    var transmit:((Int,CoopMessage)->Void)?
    var status:String {
        if host {return count==1 ? "Hosting • Waiting for players":"Hosting • \(count) players ready"}
        return count==1 ? "Looking for a local game…":"Joined • Waiting for host"
    }
    init(_ controls:GameControls,host:Bool){
        self.controls=controls;self.host=host
    }
    func connect(_ lan:LAN=LAN()){
        network=lan
        transmit={ [weak lan] in lan?.send($0,$1) }
        lan.receive={ [weak self] in self?.receive($0,from:$1) }
        lan.lost={ [weak self] in self?.lost($0) }
        lan.interrupted={ [weak self] in
            guard let g=self?.controls?.g else{return}
            g.keys.removeAll();g.stick = .zero;g.scoped=false
        }
        lan.open(host:host)
    }
    func send(_ message:CoopMessage){
        if host {for id in members where id != 0 {transmit?(id,message)}}
        else {transmit?(0,message)}
    }
    func leave(_ reason:String="",showSummary:Bool=false){
        guard let c=controls else{return}
        network?.close();network=nil
        c.stopVoice()
        let g=c.g
        g.coop=nil;g.mode = .intro;g.settingsOpen=false;g.lanNote=reason
        g.teamSummary=running && showSummary
        g.keys.removeAll();g.stick = .zero
    }
    func lost(_ id:Int){
        if !host || id==0 {leave("Connection lost");return}
        guard members.remove(id) != nil else{return}
        teammates[id]=nil;count=members.count
        if running && count==1 {leave("Teammate disconnected");return}
        if !running {send(.lobby(count))}
        else {
            if let departed=slots.removeValue(forKey:id) {
                fallen[departed]=nil;health[departed]=nil;send(.roster(health))
                if departed==boxOwner,let token=boxToken {releaseBox(token)}
            }
            publishFalls()
            if controls?.g.coop == nil {return}
        }
        releaseIfReady()
    }
    func launch(){
        guard host,!running,!reconnecting,count>1 else{return}
        network?.lockLobby()
        let seed=UInt64.random(in:1...UInt64.max)
        for (slot,id) in members.sorted().enumerated() where id != 0 {slots[id]=slot;transmit?(id,.start(seed,slot))}
        begin(seed,0)
    }
    private func begin(_ seed:UInt64,_ slot:Int){
        health=Dictionary(uniqueKeysWithValues:(0..<count).map{($0,Tuning.Player.startingHP)})
        running=true
        guard let g=controls?.g else{return}
        g.startRun(seed:seed)
        // Three tiles between neighbouring drops, clear of the plaza fountains.
        let half=1.5*Island.tileSize
        g.pos=P(slot%2==0 ? -half:half,slot<2 ? half:-half)
    }
    func request(_ message:CoopMessage){
        if host {receive(message,from:0)} else {send(message)}
    }
    func receive(_ message:CoopMessage,from id:Int){
        guard let c=controls else{return}
        let g=c.g
        if !running {
            switch message {
            case .hello where host && members.count<4:
                members.insert(id);count=members.count;send(.lobby(count))
            case .lobby(let n) where !host && (1...4).contains(n):count=n
            case .start(let seed,let slot) where !host && seed>0 && (1...3).contains(slot):
                player=slot;begin(seed,slot)
            default:break
            }
            return
        }
        guard !host || members.contains(id) else{return}
        switch message {
        case .health(let hp) where host && (1...g.maxHP).contains(hp):
            guard let sender=slots[id],fallen[sender]==nil else{return}
            health[sender]=hp;send(.roster(health))
        case .roster(let values) where !host:
            guard values.allSatisfy({Self.colours.indices.contains($0.key) && (0...g.maxHP).contains($0.value)}) else{return}
            health=values;health[player]=g.hp
        case .boxRequest(let token) where host && boxOwner==nil && !spelling && g.mode != .pause:
            let owner=slot(id)
            guard fallen[owner]==nil else{return}
            // Reserve the turn before broadcasting. Only the opener draws a word.
            beginBox(token,owner:owner)
            send(.boxStart(token,owner))
            if owner==player {promptBox()}
        case .boxStart(let token,let owner) where !host && boxOwner==nil:
            beginBox(token,owner:owner)
            if owner==player {promptBox()}
        case .boxDone(let token) where host && slot(id)==boxOwner && token==boxToken:
            releaseBox(token)
        case .boxEnd(let token) where !host && token==boxToken:
            releaseBox(token)
        case .pause(let paused) where !spelling && boxOwner==nil:
            if paused == (g.mode == .pause) {return}
            if paused {previous=g.mode}
            g.mode=paused ? .pause:previous
            g.keys.removeAll();g.stick = .zero;g.settingsOpen=false
            if host {send(message)}
        case .spell where host && boxOwner==nil && !spelling && g.mode != .pause:
            send(.round(round+1));startRound(round+1)
        case .round(let n) where !host && n>round:startRound(n)
        case .done(let n) where host && spelling && n==round:
            finished.insert(id);releaseIfReady()
        case .resume(let n) where !host && n==round && waiting:endRound()
        case .move(let pose) where host && pose.valid:teammates[id]=pose
        case .frame(let time,let kills,let players,let enemies) where !host:
            guard time>=0,time<1e8,enemies.count<=40,players.values.allSatisfy({$0.valid}),
                  enemies.allSatisfy({length($0.pos)<1000 && abs($0.height)<500 && (1...Zombie.maxHP).contains($0.hp)}) else{return}
            players[0]?.companion?.apply(to:&g.dog)
            teammates=players;teammates[player]=nil
            clockError=time-g.time;g.kills=kills
            var old=[UUID:Zombie]()
            for z in g.foes {old[z.id]=z}
            g.foes=enemies.map { e in
                var z=old[e.id] ?? Zombie(e.pos,spawnedAt:e.born)
                // Convert the host deadline to local game time. An older frame
                // must not undo a guest hit still travelling to the host.
                if let until=e.stunnedUntil,until>time {
                    z.stunnedUntil=g.time+(until-time)
                }
                z.remoteFocus=e.focus;z.focusSlot=e.slot;z.id=e.id;z.height=e.height;z.pos=e.pos;z.hp=e.hp
                return z
            }
        case .hit(let target,let damage) where host && (1...100).contains(damage):
            guard let i=g.foes.firstIndex(where:{$0.id==target}) else{return}
            g.damageEnemy(i,damage)
            if g.foes[i].hp<=0 {
                g.explosions.append(Explosion(g.foes.remove(at:i),at:g.time));g.kills+=1
            }
        case .death where host:
            let victim=slot(id)
            guard fallen[victim]==nil else{return}
            fallen[victim]=UUID();health[victim]=0
            publishFalls()
        case .fallen(let state) where !host:
            fallen=state
            for slot in state.keys where Self.colours.indices.contains(slot) {health[slot]=0}
            if let token=pending,!state.values.contains(token) {pending=nil}
        case .revive(let token,let balance) where host:
            let payer=slot(id)
            guard boxOwner==nil,!spelling,g.mode != .pause,fallen[payer]==nil,balance>=Self.reviveCost,
                  fallen.values.contains(token) else{
                if id==0 {pending=nil} else {transmit?(id,.denied(token))}
                return
            }
            applyRevive(token,payer:payer)
            send(.revived(token,payer))
        case .revived(let token,let payer) where !host:applyRevive(token,payer:payer)
        case .denied(let token) where !host && token==pending:pending=nil
        case .wipe where !host:leave("Team run ended",showSummary:true)
        default:break
        }
    }
    private func beginBox(_ token:UUID,owner:Int){
        guard let g=controls?.g else{return}
        boxOwner=owner;boxToken=token;previous=g.mode
        g.keys.removeAll();g.stick = .zero;g.scoped=false
        if owner != player {g.mode = .boxWait}
    }
    private func promptBox(){
        guard let c=controls else{return}
        let g=c.g
        // The player may have moved away while the request was in flight.
        if !g.downed {g.openBox()}
        if g.mode == .mystery {c.say()} else {finishBoxTurn()}
    }
    func finishBoxTurn(){
        guard player==boxOwner,let token=boxToken else{return}
        request(.boxDone(token))
    }
    private func releaseBox(_ token:UUID){
        boxOwner=nil;boxToken=nil
        if controls?.g.mode == .boxWait {controls?.g.mode=previous}
        if host {send(.boxEnd(token))}
    }
    private func startRound(_ n:Int){
        guard let c=controls else{return}
        let g=c.g
        round=n;finished.removeAll();completed=0;spelling=true
        g.keys.removeAll();g.stick = .zero;g.mode = .spell
        c.stopVoice();countdown=2
        g.answer="";g.note=""
    }
    func tickCountdown(_ dt:Float){
        guard countdown>0 else{return}
        countdown=max(0,countdown-dt)
        if countdown==0 {controls?.g.nextWord();controls?.say()}
    }
    func advance(){
        guard spelling,countdown==0,completed<5 else{return}
        completed+=1
        if shopping,let c=controls {
            c.stopVoice()
            c.g.mode = .shop
            c.g.note=""
        }
    }
    func finishShopping(){
        guard shopping,let g=controls?.g else{return}
        // Stay in the paused round until the host releases every player.
        waiting=true
        g.mode = .spell
        request(.done(round))
    }
    private func releaseIfReady(){
        guard host,spelling,members.isSubset(of:finished) else{return}
        send(.resume(round));endRound()
    }
    private func endRound(){
        spelling=false;waiting=false
        guard let c=controls else{return}
        let g=c.g
        g.mode = .play;g.note=""
    }
    func update(_ dt:Float,_ g:Game){
        for slot in fallen.keys {fallTime[slot]=min(Game.deathDuration,(fallTime[slot] ?? 0)+dt)}
        elapsed+=dt
        guard elapsed>=0.05 else{return}
        elapsed.formTruncatingRemainder(dividingBy:0.05)
        if host {
            var poses=[0:Teammate(g)]
            poses[0]?.companion=DogFrame(g.dog,time:g.time)
            for (id,pose) in teammates {if let slot=slots[id] {poses[slot]=pose}}
            send(.frame(g.time,g.kills,poses,g.foes.map(EnemyFrame.init)))
        } else {send(.move(Teammate(g)))}
    }
}

// A seat survives its TCP stream. Sequence numbers belong to the seat so losing
// an acknowledgement cannot repeat a hit, purchase or spelling transition.
final class LAN {
    private enum Wire:Codable {
        case identify(UUID,Int), accepted(Int), event(Int,CoopMessage), pulse(Int,Bool), goodbye
    }
    private final class Seat {
        let token:UUID
        var received=0,sent=0
        var outbox=[(Int,CoopMessage)]()
        var deadline:TimeInterval?
        init(_ token:UUID){self.token=token}
        func acknowledge(_ n:Int){outbox.removeAll{$0.0<=n}}
    }
    private final class Stream {
        let link:NWConnection
        var data=Data(),last=ProcessInfo.processInfo.systemUptime
        var id:Int?
        var sendingFrame=false
        init(_ link:NWConnection){self.link=link}
    }
    private let service="_spellcoop7._tcp"
    private var gameID=UUID().uuidString
    private var listener:NWListener?,browser:NWBrowser?
    private var timer:DispatchSourceTimer?
    private var seats=[Int:Seat](),streams=[Int:Stream]()
    private var handshakes=[ObjectIdentifier:Stream]()
    private var nextID=1
    private var hosting=false,started=false,closed=false,teamWaiting=false
    private var retryAt:TimeInterval=0
    fileprivate var gracePeriod:TimeInterval=30
    private var now:TimeInterval {ProcessInfo.processInfo.systemUptime}
    private var parameters:NWParameters {
        let tcp=NWProtocolTCP.Options()
        tcp.noDelay=true
        let p=NWParameters(tls:nil,tcp:tcp)
        p.prohibitedInterfaceTypes=[.cellular]
        return p
    }
    var receive:((CoopMessage,Int)->Void)?,lost:((Int)->Void)?
    var interrupted:(()->Void)?
    var reconnecting:Bool {teamWaiting || seats.values.contains{$0.deadline != nil}}
    private var sessionName:String {(started ? "Run-":"Join-")+gameID}
    #if os(macOS)
    // Exercise real TCP without requiring Bonjour in the local regression test.
    var localTest=false
    var testPort:NWEndpoint.Port?
    func disconnectForTest(_ id:Int){streams[id]?.link.cancel()}
    #endif
    func open(host:Bool){
        hosting=host
        let clock=DispatchSource.makeTimerSource(queue:.main)
        timer=clock
        clock.schedule(deadline:.now()+1,repeating:1)
        clock.setEventHandler{[weak self] in self?.poll()}
        clock.resume()
        if host {listen()} else {browse()}
    }
    func lockLobby(){
        started=true
        #if os(macOS)
        if localTest {return}
        #endif
        // Keep publishing the same game ID, but hide it from fresh joins.
        listener?.service=NWListener.Service(name:sessionName,type:service)
    }
    private func listen(){
        guard !closed,listener==nil else{return}
        do {
            let server=try NWListener(using:parameters)
            listener=server
            #if os(macOS)
            if !localTest {server.service=NWListener.Service(name:sessionName,type:service)}
            #else
            server.service=NWListener.Service(name:sessionName,type:service)
            #endif
            server.stateUpdateHandler={ [weak self,weak server] state in
                guard let self=self,let server=server,self.listener===server else{return}
                #if os(macOS)
                if case .ready=state {self.testPort=server.port}
                #endif
                if case .failed=state {
                    self.listener=nil;server.cancel()
                    if !self.started {self.lost?(0)}
                }
            }
            server.newConnectionHandler={ [weak self] link in
                guard let self=self,!self.closed,self.handshakes.count<6 else{link.cancel();return}
                self.attach(link)
            }
            server.start(queue:.main)
        } catch {if !started {lost?(0)}}
    }
    private func browse(){
        guard !closed,browser==nil,streams.isEmpty,handshakes.isEmpty else{return}
        #if os(macOS)
        if localTest,let port=testPort {
            attach(NWConnection(host:"127.0.0.1",port:port,using:parameters));return
        }
        #endif
        let search=NWBrowser(for:.bonjour(type:service,domain:nil),using:parameters)
        browser=search
        search.stateUpdateHandler={ [weak self,weak search] state in
            guard let self=self,let search=search,self.browser===search else{return}
            if case .failed=state {
                self.browser=nil;search.cancel()
                if self.seats.isEmpty {self.lost?(0)}
            }
        }
        search.browseResultsChangedHandler={ [weak self,weak search] results,_ in
            guard let self=self,let search=search,self.browser===search else{return}
            for result in results {
                guard case .service(let name,_,_,_)=result.endpoint else{continue}
                if self.seats.isEmpty {
                    guard name.hasPrefix("Join-") else{continue}
                    self.gameID=String(name.dropFirst(5))
                } else if name != "Run-"+self.gameID && name != "Join-"+self.gameID {continue}
                self.browser=nil;search.cancel()
                self.attach(NWConnection(to:result.endpoint,using:self.parameters))
                return
            }
        }
        search.start(queue:.main)
    }
    private func attach(_ link:NWConnection){
        let stream=Stream(link)
        handshakes[ObjectIdentifier(stream)]=stream
        link.stateUpdateHandler={ [weak self,weak stream] state in
            guard let self=self,let stream=stream else{return}
            switch state {
            case .ready where !self.hosting:
                let seat=self.seats[0] ?? Seat(UUID())
                self.seats[0]=seat
                self.write(.identify(seat.token,seat.received),on:stream)
            case .failed,.cancelled:self.drop(stream)
            default:break
            }
        }
        link.start(queue:.main);read(stream)
    }
    private func bind(_ stream:Stream,id:Int,ack:Int){
        guard let seat=seats[id],ack>=0,ack<=seat.sent else{drop(stream);return}
        if let deadline=seat.deadline,now>=deadline {drop(stream);expire(id);return}
        let first=seat.sent==0 && seat.received==0
        handshakes[ObjectIdentifier(stream)]=nil
        let old=streams[id]
        streams[id]=stream;stream.id=id
        old?.link.cancel()
        seat.deadline=nil;seat.acknowledge(ack)
        if hosting {write(.accepted(seat.received),on:stream)}
        for (n,message) in seat.outbox {write(.event(n,message),on:stream)}
        if hosting {pulse()} else if first {send(0,.hello)}
    }
    private func handle(_ packet:Wire,on stream:Stream){
        stream.last=now
        guard let id=stream.id,let seat=seats[id],streams[id]===stream else{
            guard handshakes[ObjectIdentifier(stream)] != nil else{return}
            switch packet {
            case .identify(let token,let ack) where hosting:
                if let existing=seats.first(where:{$0.value.token==token}) {
                    bind(stream,id:existing.key,ack:ack)
                } else if !started,seats.count<3,ack==0 {
                    let id=nextID;nextID+=1;seats[id]=Seat(token)
                    bind(stream,id:id,ack:ack)
                } else {drop(stream)}
            case .accepted(let ack) where !hosting:bind(stream,id:0,ack:ack)
            default:drop(stream)
            }
            return
        }
        switch packet {
        case .event(let n,let message):
            if n != 0 {
                guard n>seat.received else{return}
                guard n==seat.received+1 else{drop(stream);return}
                seat.received=n
            }
            receive?(message,id)
        case .pulse(let ack,let waiting):
            guard ack>=0,ack<=seat.sent else{drop(stream);return}
            seat.acknowledge(ack)
            if !hosting {
                if waiting && !teamWaiting {interrupted?()}
                teamWaiting=waiting
            }
        case .goodbye:expire(id)
        default:drop(stream)
        }
    }
    private func pulse(){
        let waiting=hosting && reconnecting
        for (id,stream) in streams {
            if let seat=seats[id] {write(.pulse(seat.received,waiting),on:stream)}
        }
    }
    private func poll(){
        guard !closed else{return}
        let t=now
        for stream in Array(handshakes.values)+Array(streams.values) where t-stream.last>4 {drop(stream)}
        for (id,seat) in seats where (seat.deadline ?? .infinity)<=t {expire(id)}
        guard !closed else{return}
        if hosting {listen()} else if t>=retryAt {browse()}
        pulse()
    }
    private func drop(_ stream:Stream){
        stream.link.cancel()
        if handshakes.removeValue(forKey:ObjectIdentifier(stream)) != nil {
            if !hosting {retryAt=now+0.5}
            return
        }
        guard let id=stream.id,streams[id]===stream,let seat=seats[id] else{return}
        streams[id]=nil
        if hosting && !started && seat.received==0 {expire(id);return}
        if !hosting && seat.received==0 && seat.sent==0 {seats[id]=nil;return}
        if !reconnecting {interrupted?()}
        seat.deadline=now+gracePeriod
        retryAt=now+0.5
        if hosting {pulse()}
    }
    private func expire(_ id:Int){
        guard seats.removeValue(forKey:id) != nil else{return}
        streams.removeValue(forKey:id)?.link.cancel()
        lost?(id)
        if hosting {pulse()}
    }
    func close(){
        closed=true;timer?.cancel();timer=nil
        listener?.cancel();listener=nil;browser?.cancel();browser=nil
        for stream in handshakes.values {stream.link.cancel()}
        for stream in streams.values {
            let link=stream.link
            var data=try! JSONEncoder().encode(Wire.goodbye);data.append(10)
            link.send(content:data,completion:.contentProcessed{_ in link.cancel()})
            DispatchQueue.main.asyncAfter(deadline:.now()+1){link.cancel()}
        }
        handshakes.removeAll();streams.removeAll();seats.removeAll()
    }
    func send(_ id:Int,_ message:CoopMessage){
        guard let seat=seats[id] else{return}
        switch message {
        case .move,.frame:
            if let stream=streams[id],!stream.sendingFrame {
                write(.event(0,message),on:stream,snapshot:true)
            }
        default:
            seat.sent+=1;seat.outbox.append((seat.sent,message))
            if let stream=streams[id] {write(.event(seat.sent,message),on:stream)}
        }
    }
    private func write(_ packet:Wire,on stream:Stream,snapshot:Bool=false){
        guard var data=try? JSONEncoder().encode(packet) else{return}
        data.append(10)
        if snapshot {stream.sendingFrame=true}
        stream.link.send(content:data,completion:.contentProcessed{[weak self,weak stream] error in
            guard let stream=stream else{return}
            if snapshot {stream.sendingFrame=false}
            if error != nil {self?.drop(stream)}
        })
    }
    private func read(_ stream:Stream){
        stream.link.receive(minimumIncompleteLength:1,maximumLength:32768){[weak self,weak stream] data,_,end,error in
            guard let self=self,let stream=stream,!self.closed else{return}
            if let data=data {stream.data.append(data)}
            while let index=stream.data.firstIndex(of:10) {
                guard let packet=try? JSONDecoder().decode(Wire.self,from:stream.data[..<index]) else{self.drop(stream);return}
                stream.data.removeSubrange(...index)
                self.handle(packet,on:stream)
                if self.closed {return}
            }
            if end || error != nil || stream.data.count>65536 {self.drop(stream);return}
            self.read(stream)
        }
    }
}

#if os(macOS)
func testCoop(live:Bool=false,loopback:Bool=false){
    final class Controls:GameControls {
        let g=Game(),review=Review()
        func activate(_ list:WordList){}
        func say(){}
        func stopVoice(){}
        func nextPrompt(){}
    }
    if !live {
        let controls=Controls(),g=controls.g
        g.testing=true;g.start();g.bag.ammo=0
        let stock=g.bag.rounds
        var panel=Panel(width:940,height:680)
        panel.layout(g,controls.review,aim:nil,target:nil)
        controls.handle(panel.items.first{$0.text=="Empty!   Equip bat"}!.action)
        controls.handle("f")
        precondition(g.bag.usingBat && !g.scoped && Teammate(g).valid)
        panel.layout(g,controls.review,aim:nil,target:nil)
        precondition(panel.items.contains{$0.text=="Swing"} && !panel.items.contains{$0.action=="f"})
        g.foes=[Zombie(g.pos+P(0,-1.7)),Zombie(g.pos+P(0.4,-1.2))]
        g.aimVertical(1)
        g.shoot();g.shoot()
        precondition(g.foes.map{$0.hp}==[10,9] && g.bag.rounds==stock)
        var arc=[V]()
        for t:Float in [0,0.15,0.335,0.52,1] {
            g.time=t*g.weapon.delay
            var local=[Box](),remote=[Box]()
            g.drawWeapon(at:.zero,elevation:0,into:&local)
            g.drawWeapon(at:.zero,elevation:0,mate:Teammate(g),into:&remote)
            precondition(local.map{$0.center}==remote.map{$0.center})
            precondition(local.allSatisfy{length_squared($0.center).isFinite})
            let barrel=WeaponArt.models[Weapon.batIndex].parts.count-1
            arc.append(local[barrel].center)
        }
        precondition(arc[1].x>0.6 && arc[2].z < -2.2 && arc[3].x < -0.6)
        precondition(length(arc[0]-arc[4])<0.001)
        g.foes=[Zombie(g.pos+P(0,-2.39)),Zombie(g.pos+P(0,1))]
        precondition(g.target()==0)
        g.foes[0].pos=g.pos+P(0,-2.41)
        precondition(g.target()==nil)
        g.foes=[Zombie(g.pos+P(0,-1.5))]
        g.world.walls.append((g.pos+P(0,-0.75),0.25))
        precondition(g.target()==nil)
        controls.handle("2")
        precondition(g.bag.gun==0 && g.bag.empty)
        g.mode = .spell;g.hint=false;controls.handle("1")
        precondition(g.hint && g.bag.gun==0)
        print("Passed baseball bat damage, range, cover, controls and spelling hint checks")
    }
    func waitUntil(_ condition:()->Bool){
        let deadline=Date().addingTimeInterval(10)
        while !condition() {
            precondition(live && Date()<deadline,"Co-op transition timed out")
            RunLoop.main.run(until:Date().addingTimeInterval(0.01))
        }
    }
    if loopback {
        let devices=(0..<3).map{_ in Controls()}
        defer {withExtendedLifetime(devices) {}}
        let links=(0..<3).map{_ in LAN()}
        let teams=devices.enumerated().map{Coop($0.element,host:$0.offset==0)}
        for i in devices.indices {
            devices[i].g.testing=true;devices[i].g.coop=teams[i]
            links[i].localTest=true
            if i>0 {links[i].testPort=links[0].testPort}
            teams[i].connect(links[i])
            if i==0 {waitUntil{links[0].testPort != nil}}
            else {waitUntil{teams[i].count==i+1}}
        }
        teams[0].launch()
        waitUntil{teams.allSatisfy{$0.running}}
        for device in devices {device.g.tick(3)}
        links[1].disconnectForTest(0)
        waitUntil{teams.allSatisfy{$0.reconnecting}}
        let current=devices[2].g.time
        devices[2].g.tick(1)
        precondition(devices[2].g.time==current)
        // In-flight reliable events must be delivered once in both directions.
        devices[0].g.hp=13
        let target=Zombie(P(0,-8))
        devices[0].g.foes=[target]
        teams[1].send(.hit(target.id,2))
        waitUntil{teams.allSatisfy{!$0.reconnecting && $0.health[0]==13} && devices[0].g.foes[0].hp==Zombie.maxHP-2}
        precondition(teams[1].player==1 && teams[2].player==2)
        // Accelerate expiry for this test; a lost final speller must release the rest.
        devices[0].handle("t")
        waitUntil{teams.allSatisfy{$0.spelling}}
        for i in [0,2] {
            devices[i].g.tick(2)
            for _ in 0..<5 {devices[i].handle("right")}
            devices[i].handle("return")
        }
        links[0].gracePeriod=0.1
        links[1].disconnectForTest(0)
        waitUntil{teams[0].count==2 && !teams[2].spelling && !teams[2].reconnecting}
        precondition(teams[2].health[1]==nil && teams[2].player==2)
        teams[1].leave()
        devices[2].handle("esc")
        waitUntil{devices[2].g.mode == .pause}
        devices[2].handle("endRun")
        waitUntil{devices[0].g.coop==nil}
        print("Passed multi-peer reconnect, reliable replay, timeout and intentional leave")
    }
    if !live {
        // Connection IDs can have gaps when someone leaves the lobby.
        let devices=(0..<4).map{_ in Controls()}
        // The live views own their controls. Keep the test equivalents alive through disconnect.
        defer {withExtendedLifetime(devices) {}}
        let ids=[0,2,4,7]
        let teams=devices.enumerated().map{Coop($0.element,host:$0.offset==0)}
        let host=teams[0]
        host.transmit={ id,m in teams[ids.firstIndex(of:id)!].receive(m,from:0) }
        for (index,c) in devices.enumerated(){
            c.g.testing=true;c.g.coop=teams[index]
            if index>0 {
                teams[index].transmit={ _,m in host.receive(m,from:ids[index]) }
                teams[index].send(.hello)
            }
        }
        host.launch()
        precondition(Set(Coop.colours).count==4)
        for i in devices.indices {
            precondition(teams[i].player==i && teams[i].health.count==4)
            let player=devices[i].g
            precondition(Teammate(player).parachute==true)
            player.tick(3)
            precondition(!player.parachute && player.feet==0)
            precondition(!player.swimming && !player.world.blocked(player.pos,0.45))
            for other in devices.prefix(i) {
                precondition(length(player.pos-other.g.pos)>=3*Island.tileSize)
            }
            devices[i].g.hp=10+i
        }
        devices[2].g.takeHit()
        for t in teams {precondition(t.health == [0:10,1:11,2:9,3:13])}
        devices[1].g.bag.coins=100;devices[1].g.buy(0)
        precondition(teams.allSatisfy{$0.health[1]==devices[1].g.hp && devices[1].g.hp>11})
        devices[2].g.hp=1;devices[2].g.takeHit()
        for (i,c) in devices.enumerated(){
            precondition(teams[i].health[2]==0)
            var panel=Panel(width:940,height:680)
            panel.layout(c.g,c.review,aim:nil,target:nil)
            precondition(panel.items.contains{$0.text=="DOWN"})
            for slot in 0..<4 {
                let name="P"+String(slot+1)+(slot==i ? " • You":"")
                precondition(panel.items.contains{$0.text==name && $0.color==Coop.colours[slot]})
            }
        }
        devices[3].g.bag.coins=10;devices[3].handle("v")
        precondition(teams.allSatisfy{$0.health[2]==Tuning.Player.startingHP})
        let opener=devices[1]
        let index=opener.g.world.crates.count
        opener.g.world.crates.append(opener.g.pos);opener.g.remainingBoxes=[index]
        opener.handle("x")
        precondition(opener.g.mode == .mystery && devices[0].g.mode == .boxWait)
        host.lost(ids[1])
        precondition(teams[0].boxOwner==nil && devices[2].g.mode == .play)
        for i in [0,2,3] {
            precondition(teams[i].health[1]==nil && teams[i].health[3]==13 && teams[i].player==i)
        }
        for team in teams {team.transmit=nil;team.leave()}
        print("Passed four-player colour and health display, healing, revival and disconnect checks")
    }
    let a=Controls(),b=Controls()
    a.g.testing=true;b.g.testing=true
    let host=Coop(a,host:true),guest=Coop(b,host:false)
    a.g.coop=host;b.g.coop=guest
    if live {
        if loopback {
            let local=LAN(),remote=LAN()
            local.localTest=true;remote.localTest=true
            host.connect(local)
            waitUntil{local.testPort != nil}
            remote.testPort=local.testPort;guest.connect(remote)
        } else {host.connect();guest.connect()}
    } else {
        func copy(_ m:CoopMessage)->CoopMessage {
            try! JSONDecoder().decode(CoopMessage.self,from:JSONEncoder().encode(m))
        }
        host.transmit={ [weak guest] _,m in guest?.receive(copy(m),from:0) }
        guest.transmit={ [weak host] _,m in host?.receive(copy(m),from:1) }
        guest.send(.hello)
    }
    func interrupt(_ side:Coop){
        guard live else{return}
        let seed=a.g.world.seed,coins=b.g.bag.coins
        let first=a.g.mode,second=b.g.mode
        side.network?.disconnectForTest(side.host ? 1:0)
        waitUntil{host.reconnecting && guest.reconnecting}
        let elapsed=a.g.time
        a.g.tick(1);b.g.tick(1);b.handle("w")
        precondition(a.g.time==elapsed && b.g.keys.isEmpty)
        waitUntil{!host.reconnecting && !guest.reconnecting}
        precondition(a.g.coop===host && b.g.coop===guest && guest.player==1 && a.g.world.seed==seed)
        precondition(b.g.bag.coins==coins && first==a.g.mode && second==b.g.mode)
    }
    func finishCountdown(){
        for c in [a,b] {
            let time=c.g.time
            c.handle("w");c.handle("right");c.handle("return")
            c.g.tick(1.99);c.handle("a")
            precondition(c.g.answer.isEmpty && c.g.coop?.completed==0 && c.g.time==time)
            c.g.tick(0.02);precondition(c.g.coop?.countdown==0)
        }
    }
    waitUntil{guest.count==2}
    a.handle("return")
    waitUntil{guest.running}
    precondition(a.g.world.seed==b.g.world.seed)
    precondition(a.g.parachute && b.g.parachute)
    a.g.tick(3);b.g.tick(3)
    precondition(a.g.feet==0 && b.g.feet==0 && length(a.g.pos-b.g.pos)==3*Island.tileSize)
    a.g.hp=18;b.g.hp=23
    waitUntil{host.health[1]==23 && guest.health[0]==18}
    interrupt(guest)
    b.g.bag.gun=3;b.g.yaw=1.4
    b.g.bag.powerUps=[.swim,.rapidFire,.ammoRig]
    a.handle("b");a.g.tick(0.1);b.g.tick(0.1)
    precondition(a.g.mode == .shop && a.g.time>0)
    b.handle("esc")
    waitUntil{a.g.mode == .pause && b.g.mode == .pause}
    interrupt(host)
    a.handle("help");precondition(a.g.helpOpen)
    a.handle("esc");precondition(!a.g.helpOpen && a.g.mode == .pause && b.g.mode == .pause)
    precondition(a.g.endRunLabel=="End Team Game" && b.g.endRunLabel=="Leave Game")
    let time=a.g.time
    a.g.tick(1);precondition(a.g.time==time)
    a.handle("esc")
    waitUntil{a.g.mode == .shop && b.g.mode == .play}
    a.g.foes=[Zombie(P(0,-10),spawnedAt:0)]
    a.g.tick(0.1)
    waitUntil{b.g.foes.count==1 && host.teammates.count==1}
    if !live {
        let before=b.g.time
        guest.receive(.frame(before+1,0,[:],a.g.foes.map(EnemyFrame.init)),from:0)
        precondition(b.g.time==before && abs(guest.clockStep(0.1)-0.11)<0.0001)
        guest.receive(.frame(0,0,[0:Teammate(a.g)],a.g.foes.map(EnemyFrame.init)),from:0)
        precondition(b.g.time==before && abs(guest.clockStep(0.1)-0.09)<0.0001)
    }
    let mate=host.teammates.values.first!
    precondition(mate.powerUps==b.g.bag.powerUps && a.g.bag.powerUps.isEmpty)
    precondition(mate.gun==3 && mate.yaw==b.g.yaw && a.g.bag.gun==0)
    var remote=[Box](),local=[Box]()
    a.g.drawWeapon(at:mate.pos,elevation:0,mate:mate,into:&remote)
    b.g.drawWeapon(at:mate.pos,elevation:0,into:&local)
    precondition(remote.map{$0.center}==local.map{$0.center} && remote.map{$0.size}==local.map{$0.size})
    b.g.damageEnemy(0,2)
    waitUntil{a.g.foes[0].hp==Zombie.maxHP-2}
    precondition(a.g.immobilized(a.g.foes[0]) && b.g.immobilized(b.g.foes[0]))
    b.handle("t")
    waitUntil{a.g.mode == .spell && b.g.mode == .spell}
    finishCountdown()
    a.g.answer="!";a.handle("return");a.handle("esc")
    precondition(host.completed==0 && a.g.mode == .spell)
    for _ in 1...4 {a.g.answer=a.g.word.text;a.handle("return")}
    let fifth=a.g.word.text
    a.g.answer=fifth;a.handle("return")
    precondition(a.g.word.text==fifth)
    for _ in 1...4 {b.handle("right")}
    precondition(host.shopping && guest.completed==4 && a.g.mode == .shop && b.g.mode == .spell)
    let pausedTimes=[a.g.time,b.g.time]
    a.g.tab=1
    let ammo=a.g.bag.ammo
    a.handle("2");a.handle("t")
    precondition(a.g.bag.ammo>ammo && host.shopping)
    interrupt(guest)
    precondition(host.shopping && guest.completed==4)
    b.handle("right")
    precondition(guest.shopping && b.g.mode == .shop)
    var shopPanel=Panel(width:940,height:680)
    shopPanel.layout(b.g,b.review,aim:nil,target:nil)
    b.handle(shopPanel.items.first{$0.text=="Done"}!.action)
    precondition(guest.waiting && host.shopping)
    a.g.tick(3);b.g.tick(3)
    precondition([a.g.time,b.g.time]==pausedTimes)
    a.handle("return")
    waitUntil{a.g.mode == .play && b.g.mode == .play}
    a.handle("b")
    let box=b.g.world.crates.count
    b.g.world.crates.append(b.g.pos);b.g.remainingBoxes=[box]
    b.handle("x")
    waitUntil{b.g.mode == .mystery && a.g.mode == .boxWait}
    let prompt=b.g.word.text,hostTime=a.g.time,guestTime=b.g.time
    b.g.answer=String(prompt.prefix(1))
    a.handle("t");a.handle("esc");a.handle("return")
    a.g.tick(3);b.g.tick(3)
    precondition(a.g.time==hostTime && b.g.time==guestTime && !host.spelling && !guest.spelling)
    var waitPanel=Panel(width:940,height:680)
    waitPanel.layout(a.g,a.review,aim:nil,target:nil)
    precondition(waitPanel.items.allSatisfy{$0.action.isEmpty})
    interrupt(guest)
    precondition(b.g.mode == .mystery && b.g.word.text==prompt && b.g.answer==String(prompt.prefix(1)))
    b.g.answer=prompt;b.handle("return")
    waitUntil{a.g.mode == .shop && guest.boxOwner==nil}
    precondition(b.g.mode == .result && !host.spelling)
    b.handle("return")
    a.handle("b")
    let hostBox=a.g.world.crates.count
    a.g.world.crates.append(a.g.pos);a.g.remainingBoxes=[hostBox]
    a.handle("x")
    waitUntil{a.g.mode == .mystery && b.g.mode == .boxWait}
    host.receive(.boxRequest(UUID()),from:1)
    precondition(host.boxOwner==0 && guest.boxOwner==0)
    a.handle("esc")
    waitUntil{a.g.mode == .play && b.g.mode == .play}
    a.handle("b")
    a.handle("t")
    waitUntil{guest.spelling && host.completed==0}
    finishCountdown()
    for _ in 1...5 {b.handle("right")}
    precondition(guest.shopping && a.g.mode == .spell)
    b.handle("esc")
    precondition(guest.waiting)
    for _ in 1...5 {a.handle("right")}
    a.handle("return")
    waitUntil{!guest.spelling && !host.spelling}
    if !live {
        // A third participant disconnecting must release a completed pair.
        host.members.insert(3);host.count=3
        host.transmit={ [weak guest] id,m in
            if id==1 {guest?.receive(m,from:0)}
        }
        a.handle("t");finishCountdown()
        for _ in 1...5 {a.handle("right");b.handle("right")}
        a.handle("return");b.handle("return")
        precondition(host.waiting && guest.waiting)
        host.lost(3)
        precondition(!host.spelling && !guest.spelling)
    }
    // Down the host during play. The guest cannot spend nine coins.
    a.g.hp=1;a.g.takeHit()
    waitUntil{guest.reviveTarget==0}
    precondition(a.g.downed && a.g.mode == .play && guest.health[0]==0)
    // A fallen host must never become the fallback target, even across floors.
    let id=host.teammates.keys.first!
    b.g.ground=Building.rise
    host.teammates[id]=Teammate(b.g)
    a.g.foes=[Zombie(a.g.pos+P(0,0.5))]
    a.g.foes[0].focusSlot=0
    a.g.tick(0.05)
    precondition(a.g.foes[0].focusSlot==1 && a.g.foes[0].focus?.ground==Building.rise)
    b.g.ground=0;host.teammates[id]=Teammate(b.g)
    a.g.foes.removeAll()
    a.g.tick(1);b.g.tick(1)
    precondition(a.g.deathTime>=1 && (guest.fallTime[0] ?? 0)>=1)
    a.handle("w");a.handle("b");a.handle(" ");a.handle("j")
    precondition(a.g.keys.isEmpty && a.g.mode == .play && a.g.verticalSpeed==0)
    b.g.bag.coins=9;b.handle("v")
    precondition(b.g.bag.coins==9 && !guest.buyingRevive && a.g.downed)
    b.handle("t")
    waitUntil{host.spelling && guest.spelling}
    finishCountdown()
    for _ in 1...5 {a.handle("right");b.handle("right")}
    precondition(host.shopping && guest.shopping)
    a.handle("1");a.handle("return")
    precondition(a.g.downed && host.waiting && guest.shopping)
    b.handle("return")
    waitUntil{!host.spelling && !guest.spelling}
    b.g.bag.coins=10
    var panel=Panel(width:940,height:680)
    panel.layout(b.g,b.review,aim:nil,target:nil)
    let button=panel.items.first{$0.action=="v"}!.frame
    let token=guest.fallen[0]!
    b.handle(panel.hit(CGPoint(x:button.midX,y:button.midY))!)
    b.handle("v")
    waitUntil{!a.g.downed && !guest.buyingRevive}
    interrupt(host)
    precondition(guest.health[0]==Tuning.Player.startingHP)
    precondition(b.g.bag.coins==0 && a.g.hp==Tuning.Player.startingHP && a.g.hurt>0)
    guest.receive(.revived(token,1),from:0)
    precondition(b.g.bag.coins==0)
    b.g.hp=1;b.g.takeHit()
    waitUntil{host.reviveTarget==1}
    a.g.foes=[Zombie(b.g.pos+P(0,0.5))]
    a.g.tick(0.05)
    precondition(a.g.foes[0].focusSlot==0 && host.fallTime[0]==nil)
    a.g.bag.coins=14;a.handle("v")
    waitUntil{!b.g.downed}
    precondition(a.g.bag.coins==4 && b.g.hp==Tuning.Player.startingHP)
    a.g.hp=1;a.g.takeHit()
    waitUntil{guest.reviveTarget==0}
    b.g.hp=1;b.g.takeHit()
    waitUntil{a.g.coop==nil && b.g.coop==nil}
    precondition(a.g.mode == .intro && b.g.mode == .intro)
    precondition(a.g.teamSummary && b.g.teamSummary)
    a.handle("back");b.handle("return")
    precondition(!a.g.teamSummary && !b.g.teamSummary)
    print("Passed targeting, remote weapon geometry, countdown and shared mystery box pause checks")
    print("Passed host and guest revivals, coin checks, spelling while down and team wipe")
    print("Passed co-op lobby, shared island, damage, live shop, pause and two five-word rounds",loopback ? "over loopback TCP with forced reconnects":live ? "over Bonjour/TCP with forced reconnects":"in memory")
}
#endif
