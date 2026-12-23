import SceneKit
import Cocoa
import MetalKit

let defaults=UserDefaults.standard
enum Grade:String,CaseIterable {
    case easy, medium, hard
    func points(memory:Bool)->Int {
        let base:Int
        switch self {
        case .easy: base=100
        case .medium: base=125
        case .hard: base=150
        }
        return base + (memory ? 50:0)
    }
}
struct Spelling {
    let text:String
    let grade:Grade
}
func bridgeWords()->[Spelling] {
    Grade.allCases.flatMap { grade in
        builtInWords.filter{$0.grade==grade}.shuffled().prefix(grade == .hard ? 1:2)
    }.shuffled()
}
let skins:[(name:String,price:Int,fur:Int)]=[
    ("Classic",0,0xff641c),("Glacier",500,0x36cafa),("Orchid",900,0xa25aff),
    ("Jade",1400,0x12ce8d),("Royal Gold",2000,0xffc400)]
struct Progress {
    var owned:Set<Int>=[0], equipped=0
    var balance:Int {points-owned.reduce(0){$0+skins[$1].price}}
    mutating func equip(_ id:Int){
        guard skins.indices.contains(id), owned.contains(id) || balance>=skins[id].price else {return}
        owned.insert(id);equipped=id
    }
    var points=0, streak=0, best=0
    var level:Int { points/750+1 }
    var region:String { ["Fern Forest","Frost Peaks","Ember Woods","Moon Grove"][(level-1)%4] }
    init(_ saved:UserDefaults) {
        for id in saved.array(forKey:"skins") as? [Int] ?? [] where skins.indices.contains(id) {owned.insert(id)}
        let id=saved.integer(forKey:"equipped")
        if owned.contains(id) {equipped=id}
        points=saved.integer(forKey:"points")
        streak=saved.integer(forKey:"streak")
        best=saved.integer(forKey:"best")
    }
    func save(_ saved:UserDefaults){
        saved.set(Array(owned),forKey:"skins")
        saved.set(equipped,forKey:"equipped")
        saved.set(points,forKey:"points")
        saved.set(streak,forKey:"streak")
        saved.set(best,forKey:"best")
    }
    mutating func reward(grade:Grade,memory:Bool,chest:Bool)->String {
        streak+=1
        best=max(best,streak)
        let base=grade.points(memory:memory)
        var parts=["+\(base) \(grade.rawValue) spelling"]
        points+=base
        if streak%3==0 {points+=100; parts.append("+100 streak")}
        if chest {points+=150; parts.append("+150 chest")}
        return parts.joined(separator:"    •    ")
    }
}
class Game:NSView {
    var stats=Progress(defaults)
    var award="", celebration=""
    enum Screen {case lobby, shop, playing}
    var screen=Screen.lobby, preview=0
    func begin(_ memory:Bool){
        guard screen == .lobby else {return}
        hard=memory;screen = .playing;round()
    }
    override var isFlipped:Bool {true}
    override var acceptsFirstResponder:Bool {true}
    let sky=Landscape(frame:NSMakeRect(0,0,1000,700))
    var gpu:Islands?
    let voice=NSSpeechSynthesizer()
    var deck=[Spelling](), tiles=[Character](), used=[Int]()
    var step=0, chests=defaults.integer(forKey:"chests")
    var hard=false, solved=false
    var message=""
    var buttons=[(NSRect,()->Void)]()
    var word:String {deck[step].text}
    var entered=[Character]()
    var guess:String {String(entered)}
    func start(){
        if MTLCreateSystemDefaultDevice() != nil {
            let view=Islands(frame:NSMakeRect(0,70,1000,302),options:[SCNView.Option.preferredRenderingAPI.rawValue:SCNRenderingAPI.metal.rawValue])
            view.build();gpu=view
        }
        if let view=gpu {addSubview(view)} else {addSubview(sky)}
        let overlay=Overlay(frame:bounds)
        overlay.wantsLayer=true; overlay.game=self; addSubview(overlay)
        reset()
    }
    @objc func confirmResetProgress(_ sender:Any?) {
        let alert=NSAlert()
        alert.alertStyle = .warning
        alert.messageText="Reset progress and return to level 1?"
        alert.informativeText="This permanently clears your points, streaks, best streak, chests, unlocked skins and current bridge. Your spelling list stays saved."
        alert.addButton(withTitle:"Cancel")
        alert.addButton(withTitle:"Reset Progress")
        guard alert.runModal() == .alertSecondButtonReturn else {return}
        resetProgress(defaults)
    }
    func resetProgress(_ storage:UserDefaults){
        for key in ["points","streak","best","chests","skins","equipped"] {storage.removeObject(forKey:key)}
        stats=Progress(storage)
        chests=0
        award=""; celebration=""
        reset()
    }
    func reset(){
        deck=bridgeWords(); step=0; solved=false; entered=[]; used=[]
        screen = .lobby; voice.stopSpeaking(); update()
    }
    func round(){
        solved=false; entered=[]; used=[]; message=""
        tiles=word.shuffled()
        if String(tiles)==word {tiles.reverse()}
        update(); speak()
    }
    func speak(){
        voice.stopSpeaking()
        if !CommandLine.arguments.contains("--test") && step<5 {voice.startSpeaking(word)}
    }
    func update(){
        let skin=screen == .shop ? preview:stats.equipped
        gpu?.wear(skin)
        let w=World(step,skins[skin].fur)
        sky.world=w; gpu?.advance(step); gpu?.region(stats.level)
        sky.needsDisplay=true; subviews.last?.needsDisplay=true
    }
    func choose(_ i:Int){
        guard !hard && !solved && step<5 && !used.contains(i) else {return}
        used.append(i)
        enter(tiles[i])
    }
    func enter(_ letter:Character){
        guard !solved && letter.isASCII && letter.isLetter else {return}
        entered.append(letter); message=""
        guard entered.count==tiles.count else {update();return}
        if guess==word {
            let grade=deck[step].grade
            solved=true; step+=1
            let before=stats.level
            award=stats.reward(grade:grade,memory:hard,chest:step==5)
            celebration=before != stats.level ? "Level \(stats.level) unlocked!   •   \(stats.region)" :
                (stats.streak%3==0 ? "\(stats.streak) in a row! Streak bonus!" : (step==5 ? "Treasure unlocked!" : "Great spelling!"))
            if !CommandLine.arguments.contains("--test") {stats.save(defaults)}
            if step==5 {chests+=1; if !CommandLine.arguments.contains("--test") {defaults.set(chests,forKey:"chests")}}
            if !CommandLine.arguments.contains("--test") { NSSound(named:"Glass")?.play() }
        } else {
            stats.streak=0
            if !CommandLine.arguments.contains("--test") {stats.save(defaults)}
            if hard {
                message="Incorrect spelling — "+guess.uppercased()+". Try again!"
                entered.removeAll()
                update()
                return
            }
            let prefix=zip(guess,word).prefix(while:{$0.0==$0.1}).count
            used=Array(used.prefix(prefix)); entered=Array(entered.prefix(prefix))
            message=prefix==0 ? "Try again! Tap Hint for the first letter." : "Good start! Keep going from here."
        }
        update()
    }
    func undo(){if !solved && !entered.isEmpty {entered.removeLast();if !hard {used.removeLast()};message="";update()}}
    func hint(){
        let n=zip(guess,word).prefix(while:{$0.0==$0.1}).count
        used=Array(used.prefix(n)); entered=Array(entered.prefix(n))
        message="Next letter is  "+String(Array(word)[n]).uppercased()
        update()
    }
    override func keyDown(with event:NSEvent){
        guard screen == .playing else {return}
        if event.keyCode==36 && solved { if step==5 {reset()} else {round()}; return }
        guard !solved,let c=event.charactersIgnoringModifiers?.lowercased().first else {return}
        if event.keyCode==51 {undo()}
        else if c==" " {speak()}
        else if hard {enter(c)}
        else if let i=tiles.indices.first(where:{tiles[$0]==c && !used.contains($0)}) {choose(i)}
        else if c.isLetter {message="That letter isn’t available. Try another.";update()}
    }
}
class Overlay:NSView {
    unowned var game:Game!
    override var isFlipped:Bool {true}
    override func mouseDragged(with event:NSEvent){
        if convert(event.locationInWindow,from:nil).y < 372 {game.gpu?.orbit(event.deltaX,event.deltaY)}
    }
    override func mouseDown(with event:NSEvent){
        let p=convert(event.locationInWindow,from:nil)
        game.window?.makeFirstResponder(game)
        game.buttons.first(where:{$0.0.contains(p)})?.1()
    }
    override func draw(_ dirty:NSRect){
        let g=game!, navy=0x13203e, gold=0xffd459, mint=0x64efbe
        g.buttons=[]
        func box(_ r:NSRect,_ c:Int,_ radius:CGFloat=12){
            color(c).setFill();NSBezierPath(roundedRect:r,xRadius:radius,yRadius:radius).fill()
        }
        func label(_ s:String,_ x:CGFloat,_ y:CGFloat,_ size:CGFloat,_ c:Int=0xffffff){
            let a:[NSAttributedString.Key:Any]=[.font:NSFont.systemFont(ofSize:size,weight:.heavy),.foregroundColor:color(c)]
            let z=s.size(withAttributes:a)
            s.draw(at:NSPoint(x:x-z.width/2,y:y-z.height/2),withAttributes:a)
        }
        func button(_ s:String,_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ c:Int,_ action:@escaping ()->Void){
            let r=NSMakeRect(x-w/2,y-21,w,42)
            box(r.offsetBy(dx:0,dy:4),0x0a1530);box(r,c)
            label(s,x,y,16,c==navy || c==0x304468 ? 0xffffff:navy)
            g.buttons.append((r,action))
        }
        box(NSMakeRect(0,0,1000,70),navy,0)
        label("FOX",62,35,27,gold);label("QUEST",148,35,27)
        let stats=g.stats
        label("LV \(stats.level)   •   \(stats.region)",319,21,16,mint)
        box(NSMakeRect(228,40,182,9),0x304468,4)
        let fill=CGFloat(stats.points%750)*182/750
        if fill>0 {box(NSMakeRect(228,40,fill,9),mint,4)}
        label("\(stats.points) PTS",524,21,18,gold)
        label("STREAK  \(stats.streak)    BEST  \(stats.best)",524,46,13)
        box(NSMakeRect(368,83,264,32),navy,16)
        label("BRIDGE  \(g.step)/5     •     CHESTS  \(g.chests)",500,99,15,gold)
        if g.screen == .playing {
            label(g.hard ? "MEMORY":"TILES",716,35,18,mint)
            label("\(stats.balance) to spend",890,35,16,gold)
        } else {
            button(g.screen == .shop ? "Back to modes":"Skin shop",884,33,176,gold){
                if g.screen == .shop {g.screen = .lobby}
                else {g.preview=g.stats.equipped;g.screen = .shop}
                g.update()
            }
        }
        box(NSMakeRect(0,372,1000,350),navy,0)
        box(NSMakeRect(0,372,1000,5),0x395681,0)
        if g.screen == .lobby {
            label("Choose your challenge",500,424,32)
            for i in 0...1 {
                let x=CGFloat(290+i*420), accent=i==0 ? mint:gold
                let r=NSMakeRect(x-195,465,390,156)
                box(r,0x223659,18)
                label(i==0 ? "TILES":"MEMORY",x,502,25,accent)
                label(i==0 ? "Unscramble the letter blocks":"Listen and type from memory",x,539,18)
                button(i==0 ? "Play  •  100–150 pts per word":"Play  •  150–200 pts per word",x,583,314,accent){g.begin(i==1)}
                g.buttons.append((r,{g.begin(i==1)}))
            }
            label("Finish 5 words to choose again    •    \(stats.balance) points to spend in the skin shop",500,661,16,gold)
            return
        }
        if g.screen == .shop {
            label("Skin shop    •    \(stats.balance) points to spend",500,416,27,gold)
            label("Pick a colour to preview it on your fox",500,455,17)
            for (i,skin) in skins.enumerated(){
                let x=CGFloat(144+i*178),r=NSMakeRect(x-81,485,162,105)
                if i==g.preview {box(r.insetBy(dx:-3,dy:-3),mint)}
                box(r,0x25395b)
                box(NSMakeRect(x-28,497,56,22),skin.fur,6)
                label(skin.name,x,541,17)
                label(i==stats.equipped ? "Wearing":stats.owned.contains(i) ? "Owned":"\(skin.price) pts",x,567,15,gold)
                g.buttons.append((r,{g.preview=i;g.update()}))
            }
            let id=g.preview, price=skins[id].price
            if id==stats.equipped {label("You’re wearing \(skins[id].name)",500,641,20,mint)}
            else if stats.owned.contains(id) || stats.balance>=price {
                button(stats.owned.contains(id) ? "Wear this skin":"Buy and wear  •  \(price) pts",500,639,310,mint){
                    g.stats.equip(id);g.stats.save(defaults);g.update()
                }
            } else {label("Earn \(price-stats.balance) more points to unlock this skin",500,641,19,gold)}
            return
        }
        if g.solved {
            label(g.celebration,500,420,30,gold)
            label(g.guess.uppercased(),500,478,42,mint)
            label(g.award,500,535,21)
            label("\(750-stats.points%750) points to level \(stats.level+1)",500,577,17,0xb6cbea)
            button(g.step==5 ? "Choose mode   ↵":"Next word   ↵",500,636,215,gold){if g.step==5 {g.reset()} else {g.round()}}
            return
        }
        label(g.hard ? "Listen and type the word" : "Unscramble the word",500,418,27)
        button("Hear word",150,416,154,mint){g.speak()}
        button("Hint",850,416,115,0x304468){g.hint()}
        let count=g.tiles.count
        for i in 0..<count {
            let x=500+(CGFloat(i)-CGFloat(count-1)/2)*62
            let full=i<g.entered.count
            let r=NSMakeRect(x-26,465,52,57)
            box(r,full ? (g.hard ? 0xc8ddff:mint):0x293d60)
            if full {label(String(g.entered[i]).uppercased(),x,493,28,navy)}
            else if i==g.entered.count {box(NSMakeRect(x-17,511,34,4),gold,2)}
            if !g.hard && !g.used.contains(i) {
                let b=r.offsetBy(dx:0,dy:122)
                box(b.offsetBy(dx:0,dy:5),0xce8833);box(b,gold)
                label(String(g.tiles[i]).uppercased(),x,615,29,navy)
                g.buttons.append((b,{g.choose(i)}))
            }
        }
        label(g.message.isEmpty ? (g.hard ? "Press Space to hear it again" : "Click the blocks or use your keyboard") : g.message,500,553,17,g.message.isEmpty ? 0xb6cbea:gold)
        let left=3-stats.streak%3
        let grade=g.deck[g.step].grade
        label("\(grade.rawValue.uppercased())  +\(grade.points(memory:g.hard)) points    •    \(left) more in a row for +100    •    +150 per chest",500,676,15,gold)
        button("⌫  Undo",872,551,120,0x304468){g.undo()}
    }
}
let app=NSApplication.shared
class Delegate:NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication) -> Bool { true }
}
let delegate=Delegate();app.delegate=delegate
app.setActivationPolicy(.regular)
let menu=NSMenu(), item=NSMenuItem()
menu.addItem(item);item.submenu=NSMenu()
let resetItem=item.submenu!.addItem(withTitle:"Reset Progress…",action:#selector(Game.confirmResetProgress(_:)),keyEquivalent:"")
item.submenu?.addItem(.separator())
item.submenu?.addItem(withTitle:"Quit Fox Quest",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
let edit=NSMenuItem();menu.addItem(edit);edit.submenu=NSMenu(title:"Edit")
for (name,key) in [("Cut","x"),("Copy","c"),("Paste","v"),("Select All","a")] {
    edit.submenu?.addItem(withTitle:name,action:NSSelectorFromString(name=="Select All" ? "selectAll:" : name.lowercased()+":"),keyEquivalent:key)
}
app.mainMenu=menu
let rect=NSMakeRect(0,0,1000,700)
let window=NSWindow(contentRect:rect,styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
let game=Game(frame:rect)
resetItem.target=game
window.title="Fox Quest";window.contentView=game;window.center()
game.start();window.makeKeyAndOrderFront(nil);window.makeFirstResponder(game)
app.activate(ignoringOtherApps:true)
if CommandLine.arguments.contains("--test") {
    for _ in 0..<100 {
        let sample=bridgeWords()
        assert(Set(sample.map{$0.text}).count==5)
        assert(Grade.allCases.map{ grade in sample.filter{$0.grade==grade}.count } == [2,2,1])
    }
    for memory in [false,true] {
        var trial=Progress(defaults)
        trial.points=0;trial.streak=0
        for grade in Grade.allCases {
            _=trial.reward(grade:grade,memory:memory,chest:false)
        }
        assert(trial.points==(memory ? 625:475))
    }
    print("Compiled spellings:",builtInWords.count,"100 mixed rounds and both scoring modes passed")
    print("Metal:",game.gpu?.renderingAPI == .metal)
    if let view=game.gpu {try! view.snapshot().tiffRepresentation!.write(to:URL(fileURLWithPath:"/tmp/foxscene.tiff"))}
    assert(game.screen == .lobby)
    game.begin(false);game.begin(true)
    assert(!game.hard && game.screen == .playing)
    game.stats.points=0;game.stats.streak=0;game.stats.best=0
    game.deck=bridgeWords()
    for n in 1...5 {
        game.round(); game.choose(0); game.undo(); game.hint(); assert(game.used.isEmpty)
        for c in game.word { game.choose(game.tiles.indices.first{game.tiles[$0]==c && !game.used.contains($0)}!) }
        window.display(); assert(game.solved && game.step==n)
    }
    assert(game.stats.points==850 && game.stats.level==2 && game.stats.best==5)
    RunLoop.main.run(until:Date().addingTimeInterval(1.1))
    if let view=game.gpu {try! view.snapshot().tiffRepresentation!.write(to:URL(fileURLWithPath:"/tmp/foxend.tiff"))}
    assert(game.chests==defaults.integer(forKey:"chests")+1); game.reset();game.deck[0]=Spelling(text:"abc",grade:.easy);game.begin(true)
    game.enter("a");game.enter("z")
    assert(game.guess=="az" && game.message.isEmpty && game.stats.streak==5)
    game.undo();game.enter("z");game.enter("z")
    assert(game.guess.isEmpty && game.message.contains("AZZ") && !game.solved && game.step==0)
    print("Memory retry passed")
    assert(game.stats.streak==0 && game.stats.points==850)
    for c in "abc" {game.enter(c)}
    assert(game.stats.points==1000 && game.stats.streak==1 && game.stats.best==5)
    let suite="FoxTest-"+UUID().uuidString
    let temp=UserDefaults(suiteName:suite)!
    game.stats.owned=[0];game.stats.equipped=0
    game.stats.equip(4);assert(game.stats.equipped==0)
    game.stats.equip(1);game.stats.equip(0);game.stats.equip(1)
    assert(game.stats.balance==500 && game.stats.level==2)
    game.stats.save(temp)
    let loaded=Progress(temp)
    assert(loaded.equipped==1 && loaded.balance==500)
    print("Mode lock, shop and equipment passed")
    assert(loaded.points==1000 && loaded.best==5 && loaded.streak==1 && loaded.level==2)
    temp.set(4,forKey:"chests")
    temp.set("fox forest",forKey:"list")
    game.resetProgress(temp)
    assert(game.stats.level==1 && game.stats.points==0 && game.stats.streak==0 && game.stats.best==0)
    assert(game.chests==0 && game.step==0 && !game.solved && game.used.isEmpty)
    assert(temp.string(forKey:"list")=="fox forest")
    for key in ["points","streak","best","chests","skins","equipped"] {assert(temp.object(forKey:key)==nil)}
    print("Reset passed")
    temp.removePersistentDomain(forName:suite)
    print("Rewards, levels and persistence passed"); exit(0)
}
app.run()
