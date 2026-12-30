import Foundation
import Network
import simd

struct Teammate:Codable {
    let pos:P, feet:Float, yaw:Float, underground:Bool
    let gun:Int, suit:Int, cooldown:Float, firing:Bool, scoped:Bool, swimming:Bool
    let ground:Float, sewerAccess:P, riding:Bool, climbing:Bool
    init(_ g:Game){
        gun=g.bag.gun;suit=g.bag.suit;cooldown=g.cooldown
        firing=g.keys.contains(" ");scoped=g.scoped;swimming=g.swimming
        pos=g.pos;feet=g.feet;yaw=g.yaw;underground=g.underground
        ground=g.ground;sewerAccess=g.sewerAccess;riding=g.ride != nil;climbing=g.ladder != nil
    }
    var valid:Bool {
        Weapon.catalog.indices.contains(gun) && Skin.catalog.indices.contains(suit) &&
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
    let focus:P?, slot:Int?
    init(_ z:Zombie){focus=z.focus?.pos;slot=z.focusSlot;id=z.id;pos=z.pos;height=z.height;hp=z.hp;born=z.spawnedAt}
}

enum CoopMessage:Codable {
    case hello, lobby(Int), start(UInt64,Int), pause(Bool), spell, round(Int), done(Int), resume(Int)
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
        if g.bag.coins<Self.reviveCost {return name+" down • Spell for "+String(Self.reviveCost-g.bag.coins)+" more"}
        return "Revive "+name+" • "+String(Self.reviveCost)+" coins"
    }
    func revive(){
        guard let g=controls?.g,g.hp>0,g.mode == .play,!buyingRevive,
              g.bag.coins>=Self.reviveCost,let target=reviveTarget,let token=fallen[target] else{return}
        pending=token
        request(.revive(token,g.bag.coins))
    }
    private func applyRevive(_ token:UUID,payer:Int){
        guard let g=controls?.g,let target=fallen.first(where:{$0.value==token})?.key else{return}
        fallen[target]=nil;health[target]=Tuning.Player.startingHP
        if pending==token {
            if player==payer {g.bag.coins-=Self.reviveCost}
            pending=nil
        }
        if player==target {
            g.hp=Tuning.Player.startingHP
            g.hurt=Tuning.Enemies.damageCooldown
        }
    }
    private func publishFalls(){
        if fallen.count==members.count {
            send(.wipe);leave("Team run ended")
        } else {send(.fallen(fallen))}
    }
    var members:Set<Int>=[0]
    private var finished=Set<Int>()
    private var round=0
    private(set) var spelling=false, completed=0
    private(set) var countdown:Float=0
    private var suspendedBox:(Spelling,String,Bool,String)?
    var waiting:Bool {spelling && completed==5}
    var progress:String {
        if countdown>0 {return "Team spelling in "+String(Int(ceil(countdown)))+"…"}
        return waiting ? "5/5   •   Waiting for teammates…":"Team spelling   •   Word \(completed+1) of 5"}
    private var previous=Mode.play
    private var elapsed:Float=0
    private var network:LAN?
    var transmit:((Int,CoopMessage)->Void)?
    var status:String {
        if host {return count==1 ? "Hosting • Waiting for players":"Hosting • \(count) players ready"}
        return count==1 ? "Looking for a local game…":"Joined • Waiting for host"
    }
    init(_ controls:GameControls,host:Bool){
        self.controls=controls;self.host=host
    }
    func connect(){
        let lan=LAN()
        network=lan
        transmit={ [weak lan] in lan?.send($0,$1) }
        lan.receive={ [weak self] in self?.receive($0,from:$1) }
        lan.lost={ [weak self] in self?.lost($0) }
        lan.open(host:host)
    }
    func send(_ message:CoopMessage){
        if host {for id in members where id != 0 {transmit?(id,message)}}
        else {transmit?(0,message)}
    }
    func leave(_ reason:String=""){
        guard let c=controls else{return}
        network?.close();network=nil
        c.stopVoice()
        let g=c.g
        g.coop=nil;g.mode = .intro;g.settingsOpen=false;g.lanNote=reason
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
            }
            publishFalls()
            if controls?.g.coop == nil {return}
        }
        releaseIfReady()
    }
    func launch(){
        guard host,!running,count>1 else{return}
        network?.stopListening()
        let seed=UInt64.random(in:1...UInt64.max)
        for (slot,id) in members.sorted().enumerated() where id != 0 {slots[id]=slot;transmit?(id,.start(seed,slot))}
        begin(seed,0)
    }
    private func begin(_ seed:UInt64,_ slot:Int){
        health=Dictionary(uniqueKeysWithValues:(0..<count).map{($0,Tuning.Player.startingHP)})
        running=true
        guard let g=controls?.g else{return}
        g.start(seed:seed)
        g.pos.x += [0,1.5,-1.5,3][slot] as Float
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
        case .pause(let paused) where !spelling:
            if paused == (g.mode == .pause) {return}
            if paused {
                previous=g.mode
                if previous == .mystery {c.stopVoice()}
            }
            g.mode=paused ? .pause:previous
            g.keys.removeAll();g.stick = .zero;g.settingsOpen=false
            if !paused && previous == .mystery {c.say()}
            if host {send(message)}
        case .spell where host && !spelling && g.mode != .pause:
            send(.round(round+1));startRound(round+1)
        case .round(let n) where !host && n>round:startRound(n)
        case .done(let n) where host && spelling && n==round:
            finished.insert(id);releaseIfReady()
        case .resume(let n) where !host && n==round && waiting:endRound()
        case .move(let pose) where host && pose.valid:teammates[id]=pose
        case .frame(let time,let kills,let players,let enemies) where !host:
            guard time>=0,time<1e8,enemies.count<=40,players.values.allSatisfy({$0.valid}),
                  enemies.allSatisfy({length($0.pos)<1000 && abs($0.height)<500 && (1...Zombie.maxHP).contains($0.hp)}) else{return}
            teammates=players;teammates[player]=nil
            g.time=time;g.kills=kills
            var old=[UUID:Zombie]()
            for z in g.foes {old[z.id]=z}
            g.foes=enemies.map { e in
                var z=old[e.id] ?? Zombie(e.pos,spawnedAt:e.born)
                z.remoteFocus=e.focus;z.focusSlot=e.slot;z.id=e.id;z.height=e.height;z.pos=e.pos;z.hp=e.hp
                return z
            }
        case .hit(let target,let damage) where host && (1...100).contains(damage):
            guard let i=g.foes.firstIndex(where:{$0.id==target}) else{return}
            g.foes[i].hp-=damage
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
            guard !spelling,g.mode != .pause,fallen[payer]==nil,balance>=Self.reviveCost,
                  fallen.values.contains(token) else{
                if id==0 {pending=nil} else {transmit?(id,.denied(token))}
                return
            }
            applyRevive(token,payer:payer)
            send(.revived(token,payer))
        case .revived(let token,let payer) where !host:applyRevive(token,payer:payer)
        case .denied(let token) where !host && token==pending:pending=nil
        case .wipe where !host:leave("Team run ended")
        default:break
        }
    }
    private func startRound(_ n:Int){
        guard let c=controls else{return}
        let g=c.g
        round=n;finished.removeAll();completed=0;spelling=true
        previous=g.mode
        g.keys.removeAll();g.stick = .zero;g.mode = .spell
        if previous == .mystery {suspendedBox=(g.word,g.answer,g.hint,g.note)}
        c.stopVoice();countdown=2
        g.answer="";g.note=""
    }
    func tickCountdown(_ dt:Float){
        guard countdown>0 else{return}
        countdown=max(0,countdown-dt)
        if countdown==0 {controls?.g.nextWord();controls?.say()}
    }
    func advance(){
        guard spelling,countdown==0,!waiting else{return}
        completed+=1
        if waiting {controls?.stopVoice();request(.done(round))}
    }
    private func releaseIfReady(){
        guard host,spelling,members.isSubset(of:finished) else{return}
        send(.resume(round));endRound()
    }
    private func endRound(){
        spelling=false
        guard let c=controls else{return}
        let g=c.g
        g.mode=previous;g.note=""
        if let saved=suspendedBox {
            (g.word,g.answer,g.hint,g.note)=saved
            suspendedBox=nil;c.say()
        }
    }
    func update(_ dt:Float,_ g:Game){
        for slot in fallen.keys {fallTime[slot]=min(Game.deathDuration,(fallTime[slot] ?? 0)+dt)}
        elapsed+=dt
        guard elapsed>=0.05 else{return}
        elapsed=0
        if host {
            var poses=[0:Teammate(g)]
            for (id,pose) in teammates {if let slot=slots[id] {poses[slot]=pose}}
            send(.frame(g.time,g.kills,poses,g.foes.map(EnemyFrame.init)))
        } else {send(.move(Teammate(g)))}
    }
}

// Newline-delimited JSON over a reliable, ordered local TCP stream.
final class LAN {
    private let service="_spellcoop4._tcp"
    private var listener:NWListener?,browser:NWBrowser?
    private var links=[Int:NWConnection]()
    private var buffers=[Int:Data]()
    private var nextID=1
    private var pendingFrames=Set<Int>()
    var receive:((CoopMessage,Int)->Void)?,lost:((Int)->Void)?
    func open(host:Bool){
        let tcp=NWProtocolTCP.Options()
        tcp.enableKeepalive=true
        tcp.keepaliveIdle=10
        tcp.keepaliveInterval=3
        tcp.keepaliveCount=3
        let parameters=NWParameters(tls:nil,tcp:tcp)
        parameters.prohibitedInterfaceTypes=[.cellular]
        if host {
            do {
                let server=try NWListener(using:parameters)
                listener=server
                server.service=NWListener.Service(type:service)
                server.stateUpdateHandler={ [weak self] state in
                    if case .failed=state {self?.lost?(0)}
                }
                server.newConnectionHandler={ [weak self] link in
                    guard let self=self,self.listener != nil,self.links.count<3 else{link.cancel();return}
                    self.attach(link,self.nextID);self.nextID+=1
                }
                server.start(queue:.main)
            } catch {lost?(0)}
        } else {
            let search=NWBrowser(for:.bonjour(type:service,domain:nil),using:parameters)
            browser=search
            search.stateUpdateHandler={ [weak self] state in
                if case .failed=state {self?.lost?(0)}
            }
            search.browseResultsChangedHandler={ [weak self] results,_ in
                guard let self=self,self.browser != nil,let result=results.first else{return}
                self.browser?.cancel();self.browser=nil
                self.attach(NWConnection(to:result.endpoint,using:parameters),0)
            }
            search.start(queue:.main)
        }
    }
    func stopListening(){listener?.cancel();listener=nil}
    func close(){
        stopListening();browser?.cancel();browser=nil
        for link in links.values {link.cancel()}
        links.removeAll();buffers.removeAll()
    }
    private func attach(_ link:NWConnection,_ id:Int){
        links[id]=link;buffers[id]=Data()
        link.stateUpdateHandler={ [weak self] state in
            switch state {
            case .ready:if id==0 {self?.send(0,.hello)}
            case .failed,.cancelled:self?.drop(id)
            default:break
            }
        }
        link.start(queue:.main);read(id)
    }
    private func drop(_ id:Int){
        guard let link=links.removeValue(forKey:id) else{return}
        buffers[id]=nil;link.cancel();lost?(id)
    }
    func send(_ id:Int,_ message:CoopMessage){
        guard var data=try? JSONEncoder().encode(message) else{return}
        // Drop replaceable state updates under backpressure, never inputs or phase changes.
        let snapshot:Bool
        switch message {
        case .move,.frame:snapshot=true
        default:snapshot=false
        }
        if snapshot && !pendingFrames.insert(id).inserted {return}
        data.append(10)
        links[id]?.send(content:data,completion:.contentProcessed{ [weak self] error in
            if snapshot {self?.pendingFrames.remove(id)}
            if error != nil {self?.drop(id)}
        })
    }
    private func read(_ id:Int){
        links[id]?.receive(minimumIncompleteLength:1,maximumLength:32768){ [weak self] data,_,end,error in
            guard let self=self,var buffer=self.buffers[id] else{return}
            if let data=data {buffer.append(data)}
            while let index=buffer.firstIndex(of:10){
                guard let message=try? JSONDecoder().decode(CoopMessage.self,from:buffer[..<index]) else{self.drop(id);return}
                buffer.removeSubrange(...index)
                self.receive?(message,id)
                if self.links[id]==nil {return}
            }
            if end || error != nil || buffer.count>65536 {self.drop(id);return}
            self.buffers[id]=buffer;self.read(id)
        }
    }
}

#if os(macOS)
func testCoop(live:Bool=false){
    final class Controls:GameControls {
        let g=Game(),review=Review()
        func activate(_ list:WordList){}
        func say(){}
        func stopVoice(){}
        func nextPrompt(){}
    }
    func waitUntil(_ condition:()->Bool){
        let deadline=Date().addingTimeInterval(10)
        while !condition() {
            precondition(live && Date()<deadline,"Co-op transition timed out")
            RunLoop.main.run(until:Date().addingTimeInterval(0.01))
        }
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
        host.lost(ids[1])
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
        host.connect();guest.connect()
    } else {
        func copy(_ m:CoopMessage)->CoopMessage {
            try! JSONDecoder().decode(CoopMessage.self,from:JSONEncoder().encode(m))
        }
        host.transmit={ [weak guest] _,m in guest?.receive(copy(m),from:0) }
        guest.transmit={ [weak host] _,m in host?.receive(copy(m),from:1) }
        guest.send(.hello)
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
    a.g.hp=18;b.g.hp=23
    waitUntil{host.health[1]==23 && guest.health[0]==18}
    b.g.bag.gun=3;b.g.yaw=1.4
    a.handle("b");a.g.tick(0.1);b.g.tick(0.1)
    precondition(a.g.mode == .shop && a.g.time>0)
    b.handle("esc")
    waitUntil{a.g.mode == .pause && b.g.mode == .pause}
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
    let mate=host.teammates.values.first!
    precondition(mate.gun==3 && mate.yaw==b.g.yaw && a.g.bag.gun==0)
    var remote=[Box](),local=[Box]()
    a.g.drawWeapon(at:mate.pos,elevation:0,mate:mate,into:&remote)
    b.g.drawWeapon(at:mate.pos,elevation:0,into:&local)
    precondition(remote.map{$0.center}==local.map{$0.center} && remote.map{$0.size}==local.map{$0.size})
    b.g.damageEnemy(0,2)
    waitUntil{a.g.foes[0].hp==Zombie.maxHP-2}
    b.handle("t")
    waitUntil{a.g.mode == .spell && b.g.mode == .spell}
    finishCountdown()
    a.g.answer="!";a.handle("return");a.handle("esc")
    precondition(host.completed==0 && a.g.mode == .spell)
    for _ in 1...5 {a.g.answer=a.g.word.text;a.handle("return")}
    for _ in 1...4 {b.handle("right")}
    a.handle("right");a.handle("esc")
    precondition(host.waiting && guest.completed==4 && a.g.mode == .spell)
    b.handle("right")
    waitUntil{a.g.mode == .shop && b.g.mode == .play}
    let box=b.g.world.crates.count
    b.g.world.crates.append(b.g.pos);b.g.remainingBoxes=[box]
    b.handle("x")
    precondition(b.g.mode == .mystery && !host.spelling && !guest.spelling)
    let prompt=b.g.word.text
    b.g.answer=String(prompt.prefix(1))
    a.handle("t")
    waitUntil{guest.spelling && host.completed==0}
    finishCountdown()
    for _ in 1...5 {b.handle("right")}
    precondition(guest.waiting)
    for _ in 1...5 {a.handle("right")}
    waitUntil{!guest.spelling && !host.spelling}
    precondition(b.g.mode == .mystery && b.g.word.text==prompt && b.g.answer==String(prompt.prefix(1)))
    b.g.answer=prompt;b.handle("return")
    precondition(b.g.mode == .result && a.g.mode == .shop && !host.spelling)
    b.handle("return")
    if !live {
        // A third participant disconnecting must release a completed pair.
        host.members.insert(3);host.count=3
        host.transmit={ [weak guest] id,m in
            if id==1 {guest?.receive(m,from:0)}
        }
        a.handle("t");finishCountdown()
        for _ in 1...5 {a.handle("right");b.handle("right")}
        precondition(host.waiting && guest.waiting)
        host.lost(3)
        precondition(!host.spelling && !guest.spelling)
    }
    // Down the host while shopping. The guest cannot spend nine coins.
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
    waitUntil{!host.spelling && !guest.spelling}
    b.g.bag.coins=10
    var panel=Panel(width:940,height:680)
    panel.layout(b.g,b.review,aim:nil,target:nil)
    let button=panel.items.first{$0.action=="v"}!.frame
    let token=guest.fallen[0]!
    b.handle(panel.hit(CGPoint(x:button.midX,y:button.midY))!)
    b.handle("v")
    waitUntil{!a.g.downed && !guest.buyingRevive}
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
    print("Passed targeting, remote weapon geometry, countdown and private mystery box checks")
    print("Passed host and guest revivals, coin checks, spelling while down and team wipe")
    print("Passed co-op lobby, shared island, damage, live shop, pause and two five-word rounds",live ? "over Bonjour/TCP":"in memory")
}
#endif
