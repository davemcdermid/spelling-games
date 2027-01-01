import MetalKit

func ink(_ value:Int)->NSColor {
    NSColor(srgbRed:CGFloat(value>>16)/255,green:CGFloat(value>>8 & 255)/255,blue:CGFloat(value & 255)/255,alpha:1)
}
let gold=0xffd05a, mint=0x79efbc, navy=0x102338, white=0xffffff
// AppKit can report the cursor relocation as part of the first physical
// trackpad movement, even if the player waits before touching the trackpad.
struct PointerCapture {
    private let start:TimeInterval
    private var settling=2
    init(at time:TimeInterval){start=time}
    mutating func accepts(_ delta:P,at time:TimeInterval)->Bool {
        guard time>=start,delta != .zero else{return false}
        if settling>0 {
            guard length(delta)<100 else{return false}
            settling-=1
        }
        return true
    }
}

class HUD:NSView,GameControls {
    private var pointerCapture=PointerCapture(at:0)
    private(set) var captured=false
    private var savedPointer:CGPoint?
    func syncPointer(){
        let active=g.coop?.reconnecting != true && g.mode == .play && window?.isKeyWindow==true && NSApp.isActive
        if active {capturePointer()} else {
            g.scoped=false
            releasePointer()
        }
    }
    private func capturePointer(){
        guard !captured,let window=window,let screen=NSScreen.screens.first else{return}
        let cursor=convert(window.mouseLocationOutsideOfEventStream,from:nil)
        savedPointer=nil
        NSCursor.hide()
        // Relative input works anywhere inside the view. Only relocate an
        // outside cursor so that this window receives mouse-moved events.
        if !bounds.contains(cursor) {
            let center=window.convertPoint(toScreen:convert(NSPoint(x:bounds.midX,y:bounds.midY),to:nil))
            savedPointer=CGEvent(source:nil)?.location
            CGWarpMouseCursorPosition(CGPoint(x:center.x,y:screen.frame.maxY-center.y))
        }
        CGAssociateMouseAndMouseCursorPosition(0)
        pointerCapture=PointerCapture(at:ProcessInfo.processInfo.systemUptime)
        captured=true
    }
    func releasePointer(){
        guard captured else{return}
        captured=false
        CGAssociateMouseAndMouseCursorPosition(1)
        if let point=savedPointer {CGWarpMouseCursorPosition(point)}
        NSCursor.unhide()
    }
    override func mouseMoved(with event:NSEvent){
        guard captured else{return}
        let delta=P(Float(event.deltaX),-Float(event.deltaY))
        guard pointerCapture.accepts(delta,at:event.timestamp) else{return}
        g.swipe(delta.x,vertical:delta.y)
    }
    override func mouseDragged(with event:NSEvent){mouseMoved(with:event)}
    var aimPoint:P?
    var targetIndex:Int?
    let g:Game
    let review=Review()
    var voice:NSSpeechSynthesizer?
    override var isFlipped:Bool {true}
    override var acceptsFirstResponder:Bool {true}
    required init?(coder:NSCoder){fatalError()}
    init(_ game:Game){g=game;super.init(frame:.zero);voice=game.progress.list.speaker();voice?.rate=game.spanish ? 128:145}
    var promptID=0
    func nextPrompt(){
        voice?.stopSpeaking()
        promptID+=1
        let id=promptID
        DispatchQueue.main.asyncAfter(deadline:.now()+Cue.success.duration+0.08){ [weak self] in
            guard let hud=self,hud.g.mode == .spell,hud.promptID==id else{return}
            hud.say()
        }
    }
    func say(){
        promptID+=1
        voice?.stopSpeaking()
        if voice?.startSpeaking(g.word.prompt) != true {
            if g.spanish {g.note="Translate the English clue into Spanish";return}
            if g.mode == .mystery {g.audioUnavailable()} else {g.hint=true}
        }
    }
    func releaseKey(_ k:String){
        g.keys.remove(k)
        if k=="f" {g.scoped=false}
    }
    override func keyUp(with event:NSEvent){releaseKey(key(event))}
    func key(_ e:NSEvent)->String{
        switch e.keyCode {
        case 48:return "tab"
        case 123:return "left"
        case 124:return "right"
        case 125:return "down"
        case 126:return "up"
        case 36,76:return "return"
        case 53:return "esc"
        case 51:return "delete"
        default:return e.charactersIgnoringModifiers?.lowercased() ?? ""
        }
    }
    override func keyDown(with event:NSEvent){
        if event.isARepeat {return}
        let k=key(event)
        handle(k,backwards:event.modifierFlags.contains(.shift))
        syncPointer()
    }
    func stopVoice(){voice?.stopSpeaking()}
    var jumpButton:NSRect {NSRect(x:bounds.width-148,y:bounds.height-130,width:132,height:44)}
    var menuPanel:Panel {
        let y=g.mode == .intro ? bounds.midY:max(300,bounds.midY)
        var panel=Panel(width:bounds.width,height:2*y)
        let x=panel.x
        if g.teamSummary {panel.teamResults(g)}
        else if g.bestTimesOpen {panel.leaderboard(g)}
        else if g.settingsOpen {panel.settings(g)}
        else if g.helpOpen {
            panel.title("HELP",y-151,36,gold)
            let lines=["WASD or arrows move    Mouse looks    Q/E turn",
                       "I/K tilt    R centres the view    J jumps    M opens the map",
                       "Tab switches weapons    Hold F to scope    Space fires",
                       "T spells for coins    B opens shops    P shows progress",
                       "Gold ? on radar    X opens a box for a weapon or coins",
                       g.coop==nil ? "Esc pauses or resumes the game.":"Shops stay live. Esc pauses the whole team.",
                       g.coop==nil ? "Press → to skip a word.":"Everyone must finish or skip five words to resume."]
            for (i,line) in lines.enumerated(){panel.title(line,y-98+CGFloat(i)*30,16,i%2==0 ? mint:white)}
            panel.add("ESC   Back to pause",x,y+142,310,46,"back",.primary)
        } else if g.mode == .pause {
            panel.add("ESC   Resume",x,y-65,434,46,"esc",.primary)
            if g.coop != nil {
                panel.add("Help",x,y-6,434,44,"help")
                panel.add(g.endRunLabel,x,y+56,434,44,"endRun",.warning,0xff8399)
            } else {
                panel.add("Help",x-110,y-6,210,42,"help")
                panel.add("Settings",x+110,y-6,210,42,"settings")
                panel.add("L   Word list   •   "+g.progress.list.rawValue,x,y+49,434,42,"l",.button,mint,17)
                panel.add(g.endRunLabel,x-110,y+123,210,44,"endRun",.warning,0xff8399)
                panel.add("Restart",x+110,y+123,210,44,"restart",.button,gold)
            }
        } else if let team=g.coop {
            panel.add("ESC   Cancel",x,y+72,220,42,"esc")
            if team.host && team.count>1 {panel.add("↩   Start together",x,y+10,320,46,"return",.primary)}
        } else {
            panel.add("L   Change word list     •     "+g.progress.list.rawValue,x,y-76,434,44,"l",.button,mint,17)
            panel.add("Settings",x-110,y-18,210,44,"settings",.button,mint,17)
            panel.add("Best Times",x+110,y-18,210,44,"bestTimes",.button,gold,17)
            panel.add("H   Host LAN",x-110,y+40,210,44,"h")
            panel.add("J   Join LAN",x+110,y+40,210,44,"j")
            panel.add("T   Practice",x-110,y+122,210,50,"practice")
            panel.add("↩   Start Survival",x+110,y+122,210,50,"return",.primary)
        }
        return panel
    }
    func pauseClick(_ point:NSPoint){
        guard g.mode == .intro || g.mode == .pause,let action=menuPanel.hit(point) else{return}
        handle(action)
        syncPointer()
    }
    override func mouseDown(with event:NSEvent){
        if captured {g.jump()}
        else {pauseClick(convert(event.locationInWindow,from:nil))}
    }
    override func draw(_ dirtyRect:NSRect){
        NSGraphicsContext.current!.cgContext.clear(bounds)
        if g.showingDeath {return}
        if g.mode == .review && g.coop?.reconnecting != true {drawReview();return}
        let w=bounds.width,h=bounds.height,x=w/2
        let y=g.mode == .play || g.mode == .intro ? h/2:max(300,h/2)
        func rect(_ left:CGFloat,_ top:CGFloat,_ width:CGFloat,_ height:CGFloat,_ c:Int,_ alpha:CGFloat=1){
            ink(c).withAlphaComponent(alpha).setFill()
            let area=NSRect(x:left,y:top,width:width,height:height)
            let radius:CGFloat = width>=100 && height>=30 && width<w ? 13:0
            NSBezierPath(roundedRect:area,xRadius:radius,yRadius:radius).fill()
        }
        func label(_ s:String,_ cx:CGFloat,_ top:CGFloat,_ size:CGFloat=16,_ color:Int=white){
            let attr:[NSAttributedString.Key:Any]=[.font:NSFont.systemFont(ofSize:size,weight:size>25 ? .black:.bold),.foregroundColor:ink(color)]
            let a=s as NSString
            a.draw(at:NSPoint(x:cx-a.size(withAttributes:attr).width/2,y:top),withAttributes:attr)
        }
        if g.coop?.reconnecting==true {
            rect(x-260,y-90,520,180,navy)
            label("Reconnecting…",x,y-67,30,gold)
            label("The game will continue when everyone is back.",x,y-9,17,mint)
            label("ESC   "+g.endRunLabel,x,y+40,16)
            return
        }
        func duration(_ seconds:Int)->String {String(format:"%02d:%02d",seconds/60,seconds%60)}
        func teamHealth(_ team:Coop,top:CGFloat,horizontal:Bool=false){
            var panel=Panel(width:w,height:h)
            panel.teamHealth(team,top:top,horizontal:horizontal)
            for item in panel.items {
                let r=item.frame
                if item.style == .text {label(item.text,r.midX,r.midY-item.size*0.61,item.size,item.color)}
                else {rect(r.minX,r.minY,r.width,r.height,item.style == .meter ? item.color:navy)}
            }
        }
        func drawAnswer(_ centerY:CGFloat){
            let letters=g.answerDisplay
            let spacing=min(38,454/CGFloat(max(1,letters.count)))
            let size=min(30,spacing*0.84)
            for (i,ch) in letters.enumerated(){
                let offset=CGFloat(i)-CGFloat(letters.count-1)/2
                label(String(ch),x+offset*spacing,centerY-size*0.61,size)
            }
        }
        if g.mode == .map {
            rect(0,0,w,h,navy,0.96)
            label("ISLAND MAP",x,10,24,mint)
            g.drawIslandMap(NSGraphicsContext.current!.cgContext,in:bounds)
            label("N ↑",x,37,14,gold)
            label("▲ You",x-164,h-59,15,g.coop.map{$0.colour($0.player)} ?? mint)
            if let team=g.coop {teamHealth(team,top:64)}
            label("? Supplies",x-64,h-59,15,gold)
            label("● Zombies",x+54,h-59,15,0xff6876)
            label("◆ Relics",x+164,h-59,15,0xd9a3ff)
            label(g.coop==nil ? "Paused    •    M or Esc to return":"Live    •    M or Esc to return",x,h-30,14)
            return
        }
        let clock=duration(Int(g.time))
        if let team=g.coop,team.running,g.mode != .play {
            teamHealth(team,top:14,horizontal:true)
        } else if g.mode != .intro && !g.practicing {
            rect(16,16,222,48,navy,0.93)
            WeaponArt.models[g.bag.gun].drawIcon(in:NSRect(x:24,y:24,width:74,height:32))
            label(g.bag.usingBat ? g.weapon.name:Tuning.debugGame ? "\(g.weapon.name)  ×∞":"\(g.weapon.name)  ×\(g.bag.ammo)",167,31,14)
            rect(x-68,16,136,48,navy,0.93);label(clock,x,26,23)
            rect(w-197,16,181,48,navy,0.93);label("\(g.bag.coinLabel) COINS",w-106,29,18,gold)
        }
        func healthPanel(){
            let left=w-208,top=h-74
            rect(left,top,192,60,navy,0.96)
            let fraction=CGFloat(g.hp)/CGFloat(g.maxHP)
            let tint=fraction<=0.2 ? 0xff596d:fraction<=0.5 ? gold:mint
            let heart=NSBezierPath()
            func point(_ dx:CGFloat,_ dy:CGFloat)->NSPoint {NSPoint(x:left+dx,y:top+dy)}
            heart.move(to:point(31,49))
            heart.curve(to:point(31,17),controlPoint1:point(-10,21),controlPoint2:point(20,1))
            heart.curve(to:point(31,49),controlPoint1:point(42,1),controlPoint2:point(72,21))
            heart.close()
            ink(g.hp==0 ? 0x657288:0xff365c).setFill();heart.fill()
            ink(0xffdce3).setStroke();heart.lineWidth=1.5;heart.stroke()
            ink(white).setFill()
            NSBezierPath(ovalIn:NSRect(x:left+18,y:top+17,width:6,height:5)).fill()
            label(Tuning.debugGame ? "∞ HP":"\(g.hp) / \(g.maxHP) HP",left+120,top+7,18)
            rect(left+60,top+35,118,13,0x475669)
            rect(left+60,top+35,118*fraction,13,tint)
        }
        if g.mode == .play && g.launchCount>0 {
            rect(x-55,y-142,110,104,navy,0.92)
            label(String(g.launchCount),x,y-136,76,gold)
            return
        }
        if g.mode == .play {healthPanel()}
        else if g.mode != .intro && !g.practicing {
            rect(w-196,h-42,180,35,navy)
            label("♥  \(g.hp) / \(g.maxHP) HP",w-106,h-36,18,0xff8593)
        }
        if g.mode == .play {
            if g.scoped {
                let radius=min(w,h)*0.36
                let rim=NSBezierPath(ovalIn:NSRect(x:x-radius,y:y-radius,width:radius*2,height:radius*2))
                let mask=NSBezierPath(rect:bounds)
                mask.append(rim)
                mask.windingRule = .evenOdd
                ink(0x010913).withAlphaComponent(0.68).setFill()
                mask.fill()
                ink(navy).setStroke();rim.lineWidth=9;rim.stroke()
                ink(mint).setStroke();rim.lineWidth=1;rim.stroke()
                if g.coop==nil && g.time<Tuning.instructionTime {
                    rect(w-238,106,222,32,navy,0.90)
                    label("I/K  Aim up/down   •   R  Level",w-127,113,14,mint)
                }
                let locked=targetIndex != nil
                for side:CGFloat in [-1,1] {
                    let begin:CGFloat=side<0 ? -radius:9
                    rect(x+begin,y-1,radius-9,2,navy)
                    rect(x-1,y+begin,2,radius-9,navy)
                    for i in 1...4 {
                        let offset=side*CGFloat(i)*radius/6
                        rect(x+offset-1,y-6,2,12,navy)
                        rect(x-6,y+offset-1,12,2,navy)
                    }
                }
                rect(x-74,y+radius*0.62,148,27,navy)
                label((g.sniper ? "4×":"2×")+(locked ? "  ON TARGET":"  SCOPE"),x,y+radius*0.62+4,15,locked ? gold:mint)
            }
            let point=aimPoint ?? .zero
            let cx=x+x*CGFloat(point.x), cy=y+y*CGFloat(point.y)
            func dotSight(_ radius:CGFloat,_ color:Int){
                ink(color).setFill()
                NSBezierPath(ovalIn:NSRect(x:cx-radius,y:cy-radius,width:radius*2,height:radius*2)).fill()
            }
            let radius:CGFloat=targetIndex == nil ? 3:5
            if aimPoint != nil {
                dotSight(radius+2,0x320818)
                dotSight(radius+1,white)
                dotSight(radius,0xff1326)
            }
            if let index=targetIndex,g.foes.indices.contains(index) {
                rect(x-93,h-96,186,32,navy,0.88)
                label("Zombie    \(g.foes[index].hp)/\(Zombie.maxHP) HP",x,h-90,16,white)
            }
            if g.hurt>1.66 {rect(0,0,w,h,0xee3030,0.2)}
            let radar=CGRect(x:16,y:80,width:126,height:126)
            g.drawRadar(NSGraphicsContext.current!.cgContext,in:radar)
            rect(radar.minX+5,radar.minY+5,24,21,navy,0.92)
            label("M",radar.minX+17,radar.minY+7,14,mint)
            if let team=g.coop {teamHealth(team,top:76)}
            if g.downed {
                rect(x-156,90,312,54,navy)
                label("Down • Waiting for a revive",x,106,17,gold)
                return
            }
            if let prompt=g.coop?.reviveLabel {
                let key=g.bag.spendingBalance>=Coop.reviveCost ? "V   ":""
                rect(x-154,184,308,42,navy)
                label(key+prompt,x,194,17,gold)
            }
            if g.fallingBox != nil {
                rect(radar.midX-71,radar.maxY+5,142,30,navy)
                label("Box incoming!",radar.midX,radar.maxY+11,14,gold)
            }
            if g.nearbyBox != nil {
                rect(x-153,135,306,39,navy)
                label("X   Open mystery box • One try",x,144,17,gold)
            }
            if let guide=g.nearbyGuide, g.nearbyBox==nil {
                rect(x-166,135,332,39,navy)
                label(guide.tip,x,144,17,mint)
            }
            if g.nearbyCover != nil || g.ladder != nil {
                rect(x-129,82,258,38,navy)
                label(g.ladder == nil ? "Z   "+g.ladderAction:"Climbing ladder",x,90,17,gold)
            } else if g.nearbyLine != nil || g.ride != nil || g.parachute {
                rect(x-129,82,258,38,navy)
                label(g.flightStatus ?? (g.parachute ? "Parachute deployed":g.ride != nil ? "Zip line":"Z   Ride zip line"),x,90,17,gold)
            }
            if g.time<Tuning.instructionTime {
                rect(jumpButton.minX,jumpButton.minY-42,132,36,navy)
                rect(jumpButton.minX,jumpButton.minY,132,44,g.jumpHeight>0 ? 0x42637e:mint)
                label(g.canFly ? "J / Click  Fly":"J / Click  Jump",jumpButton.midX,jumpButton.minY+11,17,navy)
                if g.coop==nil {
                    rect(w-238,69,222,32,navy,0.90)
                    label("TAB  Switch   •   1–9  Equip",w-127,76,14,mint)
                }
            }
            if g.canFly {
                rect(x-127,82,254,38,navy)
                label("J / Click again to fly",x,90,17,mint)
            }
            if let status=g.shieldStatus {
                rect(w-196,h-114,168,34,navy,0.94)
                label(status,w-112,h-107,15,gold)
            }
            if !g.canFly && !g.parachute,let building=g.world.house(g.pos) {
                let floor=Int(g.ground/building.storeyHeight)+1
                let level=g.ground>=building.roof ? "ROOFTOP":"FLOOR "+String(floor)
                rect(x-80,70,160,32,navy)
                label(level,x,77,15,gold)
            }
            if g.time<Tuning.instructionTime {
                let strip=min(w-242,720)
                rect(16,h-66,strip,42,navy,0.93)
                let help=strip<620 ? "WASD/↑↓←→   Q/E Turn   Hold F to scope   Space Fire   T Spell   B Shops   Esc Pause":"WASD / ↑↓←→ Move  Q/E Turn  Hold F to scope  SPACE Fire  T Spell  B Shops  ESC Pause"
                label(help,16+strip/2,h-54,strip<620 ? 13:15)
            }
            if g.showingGo {
                rect(x-70,y-122,140,66,navy,0.93)
                label("GO!",x,y-116,44,mint)
            }
            if g.rearDanger {
                rect(x-108,h-161,216,36,navy,0.96)
                label("▼  Zombie behind!",x,h-155,19,0xff9292)
            }
            if g.bag.empty {rect(x-183,105,366,30,navy);label("Empty!  1 Bat   T Spell   B Ammo",x,110,16,gold)}
            return
        }
        rect(0,0,w,h,navy,0.29)
        rect(x-310,y-191,620,394,0x071324,0.65)
        rect(x-310,y-200,620,394,navy,0.97)
        rect(x-310,y-200,620,6,mint)
        func action(_ s:String){
            rect(x-202,y+119,404,46,mint)
            label(s,x,y+131,18,navy)
        }
        switch g.mode {
        case .intro,.pause:
            for item in menuPanel.items {
                let r=item.frame,active=item.style == .primary
                if item.style != .text {rect(r.minX,r.minY,r.width,r.height,active ? mint:0x203c56)}
                label(item.text,r.midX,r.midY-item.size*0.61,item.size,active ? navy:item.color)
            }
            if g.teamSummary || g.settingsOpen || g.helpOpen || g.bestTimesOpen {return}
            label(g.mode == .intro ? "SPELL TO SURVIVE":g.coop==nil ? "PAUSED":"TEAM PAUSED",x,y-164,46,gold)
            if g.mode == .pause {return}
            if let team=g.coop {label(team.status,x,y-75,22,mint);return}
            label(g.lanNote,x,y+70,15,gold)
            if let best=g.bestTimes.first {label("BEST TIME   "+duration(best),x,y+157,15,gold)}
        case .boxWait:
            label("MYSTERY BOX",x,y-85,34,gold)
            label(g.coop?.boxMessage ?? "",x,y-12,23,mint)
            label("The island is paused for everyone.",x,y+40,17)
        case .mystery:
            label("MYSTERY BOX",x,y-165,34,gold)
            label("Spell it in one try for a new weapon or 10 coins.",x,y-105,19,mint)
            label(g.spanish ? "Spanish for “"+g.word.meaning+"”":"Listen and type the word",x,y-62,18)
            if g.spanish {label("TAB after a vowel or N for á é í ó ú ñ",x,y+88,15,gold)}
            rect(x-236,y-26,472,58,0x071627)
            drawAnswer(y+3)
            label("SPACE Replay    RETURN Submit",x,y+62,18,white)
            action("ESC   Give up this box")
        case .result:
            label("MYSTERY BOX",x,y-129,34,gold)
            label(g.note,x,y-40,19,mint)
            label(g.lockedGuns.isEmpty ? "All weapons unlocked!" : "\(g.remainingBoxes.count) boxes left on the island",x,y+22,17)
            action("RETURN   Back to island")
        case .spell:
            if let team=g.coop,team.waiting || team.countdown>0 {label(team.progress,x,y-15,24,mint);return}
            label((g.practicing ? "PRACTICE   •   ":"SPELL & EARN   •   ")+g.progress.list.rawValue,x,y-171,28,mint)
            if g.practicing {label(g.accuracy,x,y-117,16,gold)}
            else {
            label("\(String(describing:g.word.grade).uppercased())  •  \(g.reward) \(g.reward==1 ? "COIN":"COINS")    •    "+g.streakLabel,x,y-117,16,gold)
            }
            let clue=g.spanish ? "Spanish for “"+g.word.meaning+"”":"Listen, then type the word"
            let study=g.word.text.uppercased()+(g.spanish ? "  •  "+g.word.meaning:"")
            label(g.hint ? "Study it   "+study:clue,x,y-73,20)
            rect(x-236,y-31,472,58,0x071627)
            drawAnswer(y-2)
            label(g.note.hasPrefix("Try") ? (g.practicing ? "Try again":g.retryLabel):g.note,x,y+42,17,gold)
            label("SPACE Replay    1 Hint    → Skip    RETURN Check",x,y+(g.spanish ? 67:82),16)
            if g.spanish {label("TAB after a vowel or N for á é í ó ú ñ",x,y+90,15,mint)}
            action(g.practicing ? "ESC   Back to title":g.coop?.progress ?? "ESC   Back to island")
        case .shop:
            if g.downed {
                label("You need a teammate to revive you",x,y,21,gold)
                action("PAUSED   •   RETURN   Done")
                return
            }
            label("←  "+["HEALTH SHOP","AMMO SHOP","POWER-UPS  ·  \(g.bag.powerUps.count)/\(PowerUp.allCases.count)"][g.tab]+"  →",x,y-179,25,mint)
            label("\(g.bag.coinLabel) coins",x+227,y-174,17,gold)
            if g.tab==1 {
                for (i,item) in Weapon.catalog.enumerated(){
                    let top=y-130+CGFloat(i)*26
                    let owned=g.bag.owns(i)
                    rect(x-275,top,550,24,g.bag.gun==i ? 0x176554:0x203c56)
                    label(String(i+2),x-256,top+3,15,gold)
                    WeaponArt.models[i].drawIcon(in:NSRect(x:x-230,y:top+2,width:56,height:20))
                    label(item.name,x-100,top+3,15)
                    if Tuning.debugGame {label("Unlimited",x+109,top+3,15,mint);continue}
                    label(owned ? "\(g.bag.rounds[i]) left":"Locked",x+20,top+3,14,owned ? mint:0xb4bdc9)
                    label("+\(item.pack)",x+109,top+3,15)
                    label("\(item.price) coins",x+211,top+3,15,gold)
                }
            } else if g.tab==2 {
                for (i,power) in PowerUp.allCases.enumerated(){
                    let top=y-124+CGFloat(i)*29,item=power.info
                    let active=g.bag.powerUps.contains(power)
                    rect(x-275,top,550,26,active ? 0x176554:0x203c56)
                    rect(x-240,top+5,16,16,item.color)
                    label(String(i+1),x-258,top+4,15,gold)
                    label(item.name,x-152,top+4,15)
                    label(item.detail,x+36,top+4,14)
                    label(active ? "Active":"\(item.price) coins",x+210,top+4,15,active ? mint:gold)
                }
            } else {
                label("Health   \(g.hp) / \(g.maxHP) HP",x,y-125,15)
                for (i,row) in g.rows.enumerated(){
                    let top=y-87+CGFloat(i)*41
                    rect(x-238,top,476,36,0x203c56)
                    label("\(i+1)    "+row,x,top+7,17,gold)
                }
            }
            let help=g.tab==1 ? "← → Switch shops    •    Press 2–9 to buy ammo":g.tab==2 ? "1–7   Buy gear   •   All purchases stay active this round":"← → Switch shops • Press a number to buy"
            label(g.note.isEmpty ? help:g.note,x,y+85,15)
            action(g.coop?.shopping==true ? "PAUSED   •   RETURN   Done":g.coop==nil ? "ESC   Back to island":"LIVE   •   \(g.hp) HP   •   ESC to return")
        case .dead:
            label("GAME OVER",x,y-181,36,gold)
            label("Survived "+clock+"    •    \(g.kills) zombies stopped",x,y-132,19)
            label(g.runSummary,x,y-104,16,mint)
            label("TOP 5 SURVIVAL TIMES",x,y-75,15,gold)
            for (index,score) in g.bestTimes.enumerated(){
                let top=y-51+CGFloat(index)*27
                rect(x-120,top,240,26,0x203c56)
                let color=index==0 ? gold:mint
                label("#\(index+1)",x-80,top+3,16,color)
                label(duration(score),x+35,top+3,16,color)
            }
            label(g.offerAssist ? "A   Try slower spawns this run     •     P   Spelling progress":"P   Spelling progress",x,y+88,15)
            action("RETURN   Try again")
        default:break
        }
    }
}

func test(){
    var capture=PointerCapture(at:10)
    precondition(!capture.accepts(P(8,0),at:9))
    precondition(!capture.accepts(.zero,at:11))
    precondition(!capture.accepts(P(524,-120),at:60))
    precondition(capture.accepts(P(2,-1),at:60.01))
    precondition(capture.accepts(P(-3,4),at:60.02))
    precondition(capture.accepts(P(130,0),at:60.03))
    capture=PointerCapture(at:70)
    precondition(!capture.accepts(P(-524,0),at:71))
    print("Passed trackpad capture and recapture checks")
    let g=Game();g.testing=true;g.start()
    precondition(g.hp==Tuning.Player.startingHP && g.bag.ammo==10 && g.bag.gun==0)
    for word in WordList.allCases.flatMap({$0.words}) where !word.phrase.isEmpty {
        precondition(word.prompt==word.text+". "+word.phrase+" [[slnc 1000]] "+word.text+".")
    }
    testSounds()
    testTouchControls()
    testPanel();testCoop()
    final class MapControls:GameControls {
        let g=Game(),review=Review()
        func activate(_ list:WordList){}
        func say(){}
        func stopVoice(){}
        func nextPrompt(){}
    }
    let session=MapControls(),run=session.g
    run.testing=true
    session.handle("practice")
    precondition(run.practicing && run.mode == .spell)
    run.answer="!";session.handle("return")
    run.answer=run.word.text;session.handle("return")
    precondition(run.attempts==2 && run.correctAnswers==1 && run.bag.coins==0)
    session.handle("esc");precondition(run.mode == .intro && !run.practicing)
    var launchSounds=[Cue]()
    run.playSound={launchSounds.append($0)}
    session.handle("return")
    let initial=run.spawn
    run.swipe(10,vertical:10);run.beginFire();run.jump()
    let touches=TouchControls()
    touches.begin(0,action:"move",point:CGPoint(x:66,y:0),origin:.zero,game:run)
    precondition(run.stick.x==1 && run.yaw != 0 && run.cameraPitch != 0 && run.keys.isEmpty)
    touches.clear(run)
    session.handle("esc");session.handle("b");session.handle("t");run.tick(1)
    precondition(run.mode == .pause && run.launchCount==3)
    session.handle("esc")
    for _ in 0..<3 {run.tick(1)}
    precondition(run.showingGo && launchSounds == [.countdown,.countdown,.countdown,.go])
    run.tick(0.7);precondition(!run.showingGo)
    run.mode = .spell;run.nextWord();run.answer=run.word.text;run.check()
    precondition(run.coinsEarned==run.bag.coins && run.coinsEarned>0 && run.attempts==1)
    for _ in 0..<2 {
        run.start();run.foes=[Zombie(run.pos-run.forward)]
        precondition(run.rearDanger)
        run.yaw = .pi;precondition(!run.rearDanger)
        run.hp=1;run.takeHit()
    }
    precondition(run.offerAssist)
    session.handle("a")
    precondition(run.assisted && run.spawn==initial*2 && run.attempts==0 && run.coinsEarned==0)
    run.startRun();precondition(!run.assisted && run.spawn==initial)
    print("Passed practice, launch input, cues, pause, summary, rear warning and one-run assistance checks")
    let controls=MapControls(),mapGame=controls.g
    mapGame.testing=true;mapGame.start();mapGame.bag.coins=17;mapGame.time=32
    controls.handle("esc")
    var menu=Panel(width:940,height:680)
    menu.layout(mapGame,controls.review,aim:nil,target:nil)
    let button=menu.items.first{$0.action=="endRun"}!.frame
    mapGame.tick(1);controls.handle(menu.hit(CGPoint(x:button.midX,y:button.midY))!)
    precondition(mapGame.mode == .intro)
    menu.layout(mapGame,controls.review,aim:nil,target:nil)
    let scores=menu.items.first{$0.action=="bestTimes"}!.frame
    controls.handle(menu.hit(CGPoint(x:scores.midX,y:scores.midY))!)
    precondition(mapGame.bestTimesOpen && !menu.acceptsTouches(for:mapGame))
    menu.layout(mapGame,controls.review,aim:nil,target:nil)
    precondition(menu.items.contains{$0.text.contains("first time")})
    mapGame.bestTimes=[121,65,48,30,9]
    menu.layout(mapGame,controls.review,aim:nil,target:nil)
    precondition(menu.items.contains{$0.text=="02:01"} && menu.items.contains{$0.text=="00:09"})
    controls.handle("back")
    precondition(!mapGame.bestTimesOpen && mapGame.mode == .intro)
    mapGame.testing=true;mapGame.start()
    for close in ["m","esc"] {
        controls.handle("w");controls.handle("m")
        let time=mapGame.time
        mapGame.tick(1)
        precondition(mapGame.mode == .map && mapGame.keys.isEmpty && mapGame.time==time)
        controls.handle("t");precondition(mapGame.mode == .map)
        controls.handle(close);precondition(mapGame.mode == .play)
    }
    controls.handle("t");controls.handle("m")
    precondition(mapGame.mode == .spell && mapGame.answer=="m")
    // The water between bridges must stay solid even with fractional tile widths.
    for size in [421,637] {
        let ctx=CGContext(data:nil,width:size,height:size,bitsPerComponent:8,bytesPerRow:size*4,
                          space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        mapGame.drawRadar(ctx,in:CGRect(x:0,y:0,width:size,height:size),overview:true)
        let pixels=ctx.data!.assumingMemoryBound(to:UInt32.self)
        let row=size-1-Int(Double(size)*300/560)
        let samples=(300*size/560...400*size/560).map{pixels[row*size+$0]}
        precondition(Set(samples).count==1,"River seams on island map")
    }
    print("Passed island map controls, river rendering and pause checks")
    testExploration()
    testGrenades()
    let pacing=Game()
    pacing.testing=true;pacing.start()
    let initialDelay=Tuning.Enemies.initialInterval*Tuning.Enemies.medium.delay
    precondition(pacing.foes.isEmpty && pacing.spawn==initialDelay && pacing.zombieSpeed==Tuning.Enemies.initialSpeed)
    pacing.mode = .spell;pacing.tick(60)
    precondition(pacing.time==0 && pacing.spawn==initialDelay)
    pacing.mode = .play
    for _ in 0..<79 {pacing.tick(0.0625)}
    precondition(pacing.foes.isEmpty && pacing.time<5)
    pacing.mode = .map;pacing.tick(10);pacing.mode = .play
    pacing.tick(0.0625)
    precondition(pacing.time==5 && pacing.foes.count==1 && pacing.spawn==initialDelay-5)
    print("Passed five-second opening spawn and paused countdown checks")
    pacing.spawn=0.125
    pacing.tick(0.0625)
    precondition(pacing.spawn==0.0625 && pacing.foes.count==1)
    pacing.tick(0.0625)
    precondition(pacing.spawn==pacing.spawnInterval)
    for difficulty in Game.Difficulty.allCases {
        pacing.difficulty=difficulty
        pacing.time=0
        var expected=Tuning.Enemies.initialInterval
        for _ in 0..<5 {
            let interval=max(expected,Tuning.Enemies.minimumInterval)*difficulty.delay
            precondition(abs(pacing.spawnInterval-interval)<0.0001)
            pacing.time+=Tuning.Enemies.intervalHalfLife
            expected*=0.5
        }
        pacing.time=Float(difficulty.cap)*Tuning.Enemies.limitGrowthTime*difficulty.delay
        precondition(pacing.zombieLimit==difficulty.cap)
    }
    pacing.difficulty = .medium
    pacing.time=Tuning.Enemies.maxSpeed*Tuning.Enemies.secondsPerSpeedIncrease
    precondition(pacing.zombieSpeed==Tuning.Enemies.maxSpeed)
    pacing.showLength=true
    pacing.answer="a"
    precondition(pacing.answerDisplay.count==pacing.word.text.count)
    pacing.effects=false
    pacing.playSound={_ in preconditionFailure()}
    precondition(pacing.playSound == nil)
    pacing.playSound=nil
    pacing.start()
    precondition(pacing.foes.isEmpty && pacing.spawn==initialDelay && pacing.zombieLimit==Tuning.Enemies.startingLimit)
    do {
        let trial=Game()
        trial.testing=true;trial.start();trial.bag.gun=2
        trial.foes=[Zombie(trial.pos+P(0,-4)),Zombie(trial.pos+P(0,-7))]
        trial.foes[1].height=1.0
        trial.aimVertical(atan(0.6/4)/Tuning.Player.tiltSensitivity)
        trial.shoot()
        precondition(trial.kills==1 && trial.foes.count==1)
        precondition(trial.foes[0].height==1.0 && trial.foes[0].hp==Zombie.maxHP-trial.weapon.damage)
        print("Passed simultaneous headshot and body damage checks")
    }
    for gun in Weapon.catalog.indices where gun != Weapon.grenadeIndex {
        let trial=Game()
        trial.testing=true;trial.start();trial.bag.gun=gun;trial.bag.ammo=20
        trial.foes=[Zombie(P(0,-4))]
        let damage=trial.weapon.damage
        let shots=(Zombie.maxHP+damage-1)/damage
        for shot in 1...shots {
            trial.cooldown=0;trial.shoot()
            if shot<shots {precondition(trial.foes[0].hp==Zombie.maxHP-shot*damage)}
        }
        precondition(trial.kills==1 && trial.foes.isEmpty && trial.bag.ammo==20-shots)
    }
    let firing=Game()
    firing.testing=true;firing.start()
    firing.foes=[];firing.bag.gun=3
    let initialRounds=100
    let expectedRounds=1+Int(2/firing.weapon.delay)
    for fps in [30,60,120] {
        firing.bag.ammo=initialRounds
        firing.cooldown = -10
        firing.beginFire()
        precondition(firing.bag.ammo==initialRounds-1 && firing.cooldown==firing.weapon.delay)
        for _ in 0..<(fps*2) {firing.tick(1/Float(fps))}
        firing.keys.remove(" ")
        precondition(initialRounds-firing.bag.ammo==expectedRounds)
        firing.tick(0.1)
        precondition(initialRounds-firing.bag.ammo==expectedRounds)
    }
    print("Held fire at 30, 60 and 120 FPS:",expectedRounds,"shots in two seconds")
    let shop=Game()
    shop.testing=true;shop.start();shop.tab=1
    precondition(shop.rows.count==8)
    shop.bag.coins=999
    for i in shop.lockedGuns {shop.buy(i)}
    precondition(shop.bag.guns==Bag().guns && shop.bag.coins==999)
    for p in shop.world.crates {precondition(!shop.world.blocked(p,0.46),"Blocked box at "+String(describing:p))}
    shop.openBox();precondition(shop.mode == .play)
    shop.remainingBoxes=Set(shop.world.crates.indices)
    shop.pos=shop.world.crates[0];shop.openBox()
    precondition(shop.mode == .mystery && shop.nearbyBox==nil)
    shop.tick(10);precondition(shop.time==0)
    shop.answer="x";shop.finishBox(awardCoins:true)
    shop.answer=shop.word.text;shop.finishBox(awardCoins:false)
    precondition(shop.mode == .result && shop.bag.guns==Bag().guns)
    shop.mode = .play;shop.openBox();precondition(shop.mode == .play)
    shop.pos=shop.world.crates[1];shop.openBox();shop.audioUnavailable()
    precondition(shop.nearbyBox==1)
    precondition(shop.bag.coins==999)
    shop.mode = .play;shop.pos=shop.world.crates[12];shop.openBox()
    var expected=shop.bag
    expected.coins+=10
    shop.answer=shop.word.text;shop.finishBox(awardCoins:true)
    precondition(shop.mode == .result && shop.bag==expected && shop.note.contains("10 coins"))
    precondition(!shop.remainingBoxes.contains(12))
    shop.bag.coins=999
    let unlockOrder=["Carbine","SMG","Blaster","Shotgun","Sniper rifle","Arc cannon"]
    for i in 1...shop.lockedGuns.count {
        shop.mode = .play;shop.pos=shop.world.crates[i];shop.openBox()
        let previous=shop.bag.guns
        shop.answer=shop.word.text;shop.finishBox(awardCoins:false)
        precondition(shop.weapon.name==unlockOrder[i-1])
        precondition(shop.mode == .result && shop.bag.guns==previous | (1<<shop.bag.gun))
        precondition(shop.bag.guns.nonzeroBitCount==i+2 && shop.bag.coins==999)
    }
    precondition(shop.remainingBoxes.isEmpty)
    let previousWeapon=shop.bag.gun
    shop.buy(99);precondition(shop.bag.gun==previousWeapon && shop.bag.coins==999)
    shop.equip(0);shop.bag.ammo=2
    shop.equip(6);precondition(shop.bag.ammo==5)
    shop.buy(0);shop.buy(6)
    precondition(shop.bag.gun==6 && shop.bag.coins==987 && shop.bag.ammo==25)
    shop.equip(0);precondition(shop.bag.ammo==22)
    shop.equip(6);precondition(shop.bag.ammo==25)
    shop.tab=2
    for (i,power) in PowerUp.allCases.enumerated(){
        shop.bag.coins=power.info.price-1;shop.buy(i)
        precondition(!shop.bag.powerUps.contains(power))
        shop.bag.coins+=1;shop.buy(i)
        precondition(shop.bag.coins==0 && shop.bag.powerUps.count==i+1)
        shop.bag.coins=100;shop.buy(i)
        precondition(shop.bag.coins==100 && shop.bag.powerUps.contains(power))
    }
    shop.tab=1
    let saved=shop.bag
    precondition(saved.guns==255 && saved.gun==6 && saved.powerUps==Set(PowerUp.allCases))
    shop.mode = .play;shop.pos=P(0,6)
    shop.foes=(1...6).map{Zombie(P(0,6-Float($0)))}
    shop.shoot();precondition(shop.foes.map{$0.hp}==[6,6,6,6,6,10])
    shop.equip(4);shop.cooldown=0;shop.shoot()
    precondition(shop.foes.map{$0.hp}==[6,10])
    shop.foes=[Zombie(P(0,-34))]
    precondition(shop.target()==nil)
    shop.equip(5);precondition(shop.target()==0)
    shop.start()
    precondition(shop.bag==Bag() && shop.remainingBoxes.isEmpty)
    let lens=[V(0,1.22,0,1),V(1,0,0,0),V(0,0,-1,2)]
    precondition(projectAim(P(0,-8),camera:lens) == P.zero)
    precondition(projectAim(P(-2,-8),camera:lens) == P(-0.5,0))
    precondition(projectAim(P(0,8),camera:lens) == nil)
    let cam=Game()
    cam.testing=true;cam.start()
    precondition(cam.cameraDistance()==4.8)
    // Use a detached cottage so both samples are outside neighbouring buildings.
    let house=cam.world.buildings.first{$0.center==P(-60,-98)}!
    cam.yaw=atan2(-house.front.x,house.front.y)
    cam.pos=house.point(P(0,-house.halfDepth-0.75))
    precondition(cam.cameraDistance()==0)
    cam.pos=house.point(P(0,-house.halfDepth-2.8))
    precondition(cam.cameraDistance()>1.85 && cam.cameraDistance()<3.5)
    cam.pos=P(0,233)
    precondition(!cam.world.blocked(cam.pos,0.45) && cam.world.blocked(P(3,233),0.45))
    cam.scoped=true;precondition(cam.cameraDistance()==0)
    let lamp=CameraObstacle(Box(P(0,3),2,0.14,4,0.14,0))
    let roof=CameraObstacle(Box(P(0,3),3.1,4,0.4,3,0))
    for obstacle in [lamp,roof] {
        precondition(obstacle.limit(from:.zero,along:P(0,1),maximum:4.8)<3)
        precondition(obstacle.limit(from:.zero,along:P(0,-1),maximum:4.8)==4.8)
    }
    cam.scoped=false;cam.pos = .zero;cam.yaw=0
    let low=CameraObstacle(Box(P(0,1.5),0.8,8,1.6,0.2,0))
    let pole=CameraObstacle(Box(P(0.28,1.45),3,0.16,6,0.16,0))
    cam.world.obstacles=ObstacleGrid([low])
    precondition(cam.cameraClearance(CameraView.normal)==0)
    let high=cam.cameraView()
    precondition(high.distance==4.8 && high.arm.y>CameraView.normal.y)
    cam.world.obstacles=ObstacleGrid([pole])
    var tracker=CameraFollow()
    let side=tracker.view(cam,dt:1/60)
    precondition(side.distance==4.8 && side.arm.x<0)
    cam.world.obstacles=ObstacleGrid()
    let easing=tracker.view(cam,dt:1/60)
    precondition(easing.arm.x>side.arm.x && easing.arm.x<CameraView.normal.x)
    for _ in 0..<60 {_=tracker.view(cam,dt:1/60)}
    precondition(tracker.view(cam,dt:1/60).arm==CameraView.normal)
    cam.foes=[Zombie(cam.pos-cam.forward)]
    let pursuit=cam.cameraView()
    precondition(pursuit.distance>1.85 && pursuit.arm.y>CameraView.normal.y)
    cam.foes=[]
    cam.world.obstacles=ObstacleGrid([low,roof])
    precondition(cam.cameraDistance()==0)
    print("Passed elevated, sideways, smooth recovery and enclosed camera checks")
    let burst=Game()
    burst.testing=true;burst.start();burst.bag.gun=2
    burst.foes=[Zombie(P(0,-2)),Zombie(P(-1,-4)),Zombie(P(1,-5))]
    burst.shoot()
    precondition(burst.foes.map{$0.hp}==[5,5,5] && burst.bag.ammo==4)
    precondition(burst.explosions.isEmpty)
    var sounds=[Cue]()
    burst.playSound={sounds.append($0)}
    burst.cooldown=0;burst.shoot();precondition(burst.kills==3)
    precondition(burst.explosions.count==3 && sounds == [.blaster,.burst])
    burst.mode = .spell;burst.tick(1);precondition(burst.explosions.count==3)
    burst.mode = .play;burst.tick(0.8);precondition(burst.explosions.isEmpty)
    var elevated=Zombie(P(0,-4));elevated.height=9
    var fragments=[Box]()
    Explosion(elevated,at:0).draw(at:0.2,into:&fragments)
    precondition(!fragments.isEmpty && fragments.allSatisfy{$0.center.y>=9})
    let emerging=Game()
    emerging.testing=true;emerging.start()
    for _ in 0..<80 {emerging.tick(0.0625)}
    let birth=emerging.foes[0].pos,look=emerging.foes[0].look
    precondition(emerging.target()==nil && emerging.foes[0].bodyBase(in:emerging.world,time:emerging.time)<(-2.24))
    emerging.pos=birth+P(0,0.8)
    for _ in 0..<34 {emerging.tick(0.05)}
    precondition(emerging.foes[0].pos==birth && emerging.hp==Tuning.Player.startingHP)
    emerging.tick(0.15)
    precondition(emerging.hp<Tuning.Player.startingHP && emerging.foes[0].look==look)
    print("Passed zombie emergence and delayed attack checks")
    g.foes=[Zombie(P(0,-14))]
    g.shoot();precondition(g.kills==0 && g.bag.ammo==9 && g.foes.map{$0.hp}==[9])
    g.scoped=true
    precondition(g.target()==0)
    g.swipe(100);precondition(g.yaw>0 && g.target()==nil)
    g.swipe(-100);g.scoped=false
    let miss=Game()
    miss.testing=true;miss.start();miss.bag.ammo=Weapon.catalog.count
    miss.foes=[Zombie(P(0,6.5)),Zombie(P(1,6)),Zombie(P(5,-3))]
    for gun in Weapon.catalog.indices where gun != Weapon.grenadeIndex {
        miss.bag.gun=gun;miss.cooldown=0
        let ammo=miss.bag.ammo
        miss.shoot()
        precondition(miss.bag.ammo==ammo-1 && miss.foes.allSatisfy{$0.hp==10})
    }
    miss.bag.gun=0;miss.foes=[Zombie(P(0.55,-3))]
    precondition(miss.shotTarget(assist:0.04)?.index==0)
    miss.scoped=true;precondition(miss.target()==nil)
    miss.scoped=false;miss.foes[0].pos.x=0.9
    precondition(miss.shotTarget(assist:0.04)==nil)
    miss.bag.gun=4;precondition(miss.target()==0)
    let movement=Game()
    movement.testing=true
    for (key,delta) in ["up":P(0,-1),"down":P(0,1),"left":P(-1,0),"right":P(1,0),"w":P(0,-1),"a":P(-1,0),"s":P(0,1),"d":P(1,0)] {
        movement.start()
        let start=movement.pos
        movement.keys=[key];movement.tick(0.1)
        precondition(length(movement.pos-start-delta*0.5)<0.00001 && movement.yaw==0)
    }
    movement.keys=["q"];movement.tick(0.1);precondition(movement.yaw<0)
    movement.keys=["e"];movement.tick(0.1);precondition(movement.yaw==0)
    g.mode = .spell;g.tick(5);precondition(g.time==0)
    g.swipe(100);precondition(g.yaw==0)
    for _ in 0..<2 {
        g.answer="x";g.check();precondition(g.bag.coins==0 && g.reward==Tuning.Spelling.retry)
    }
    g.answer=g.word.text;g.check();precondition(g.bag.coins==Tuning.Spelling.retry && !g.retry)
    let n=g.reward;g.answer=g.word.text;g.check();precondition(g.bag.coins==n+Tuning.Spelling.retry)
    g.mode = .play;g.foes=[Zombie(g.pos)]
    let patient=Game()
    let packs=Tuning.Player.healthPacks
    precondition(!packs.isEmpty && patient.rows.count==packs.count)
    for (i,pack) in packs.enumerated(){
        if i>0 {
            let previous=packs[i-1]
            precondition(pack.cost>previous.cost && pack.hp*previous.cost>previous.hp*pack.cost)
        }
        patient.hp=1;patient.bag.coins=pack.cost-1;patient.buy(i)
        precondition(patient.hp==1 && patient.bag.coins==pack.cost-1)
        patient.bag.coins=pack.cost;patient.buy(i)
        precondition(patient.hp==min(patient.maxHP,1+pack.hp) && patient.bag.coins==0)
        patient.hp=patient.maxHP-1;patient.bag.coins=pack.cost*2;patient.buy(i);patient.buy(i)
        precondition(patient.hp==patient.maxHP && patient.bag.coins==pack.cost)
    }
    print("Passed health pack pricing, affordability and cap checks")
    // Repeated purchases must credit only the HP still missing.
    g.hp=1
    let purchases=(g.maxHP-1+packs[0].hp-1)/packs[0].hp
    g.bag.coins=purchases*packs[0].cost
    for _ in 0..<purchases {
        let before=g.hp,gain=g.healAmount(0)
        g.buy(0)
        precondition(g.hp==before+gain)
    }
    precondition(g.hp==g.maxHP && g.bag.coins==0)
    let damage=Tuning.Enemies.damage
    let lethalHit=(g.maxHP+damage-1)/damage
    for hit in 1...lethalHit {
        g.hurt=0;g.tick(0.01)
        precondition(g.hp==max(0,g.maxHP-hit*damage))
        precondition(g.mode == (hit==lethalHit ? .dead:.play))
    }
    let score=Int(g.time)
    precondition(g.bestTimes==[score] && g.showingDeath)
    let stopped=g.time
    g.tick(1)
    precondition(g.showingDeath && g.deathTime==1 && g.time==stopped)
    g.tick(Game.deathDuration)
    precondition(!g.showingDeath && g.mode == .dead && g.time==stopped)
    g.start()
    precondition(g.bag==Bag() && g.hp==Tuning.Player.startingHP && g.time==0 && g.bestTimes==[score])
    let learner=Game()
    learner.testing=true;learner.start()
    let sample=WordList.defaultList.words[0]
    for helped in [false,true,false] {
        learner.word=sample;learner.hint=helped;learner.answer=sample.text;learner.check()
    }
    learner.word=sample;learner.answer="x";learner.check()
    learner.answer=sample.text;learner.check()
    learner.remainingBoxes=[0,1]
    learner.pos=learner.world.crates[0];learner.openBox()
    learner.word=sample;learner.answer=sample.text;learner.finishBox()
    learner.mode = .play;learner.pos=learner.world.crates[1];learner.openBox()
    learner.word=sample;learner.answer="x";learner.finishBox()
    learner.start()
    let record=learner.progress[sample.text]
    precondition(record.independent==3 && record.assisted==2 && record.mistakes==2)
    precondition(learner.progress.csv.contains("\(sample.text),\(sample.grade),3,2,5,2,"))
    let review=Review()
    review.open(learner)
    precondition(review.words==[sample.text] && review.completed==1)
    review.handle("down",learner);precondition(review.words==[sample.text])
    review.handle("esc",learner);precondition(learner.mode == .play)
    let suite="test.spelling."+UUID().uuidString
    let store=UserDefaults(suiteName:suite)!
    var history=ProgressLog()
    history.submit(sample.text,correct:true,hinted:false,defaults:store)
    history.submit(sample.text,correct:true,hinted:true,defaults:store)
    let restored=ProgressLog(defaults:UserDefaults(suiteName:suite))
    precondition(restored.csv==history.csv && restored[sample.text].total==2)
    let board=Game()
    for score in [40,12,88,23,70,99] {board.recordTime(score,defaults:store)}
    precondition(store.array(forKey:Game.scoreKey) as? [Int] == [99,88,70,40,23])
    board.loadSettings(store)
    board.effects=false;board.showLength=true;board.seasonChoice = .winter;board.difficulty = .hard
    let fresh=Game()
    fresh.loadSettings(UserDefaults(suiteName:suite)!)
    precondition(!fresh.effects && fresh.showLength && fresh.season == .winter && fresh.difficulty == .hard)
    testWordLists(store)
    store.removePersistentDomain(forName:suite)
    print("Passed spelling history, review and CSV tests")
    print("Passed gameplay and inventory checks with",WordList.defaultList.words.count,"words")
}
if CommandLine.arguments.contains("--test-reconnect"){testCoop(live:true,loopback:true);exit(0)}
if CommandLine.arguments.contains("--test-lan"){testCoop(live:true);exit(0)}
if CommandLine.arguments.contains("--test-coop"){testCoop();exit(0)}
#if SURVIVAL_DEBUG
if CommandLine.arguments.contains("--test"){
    let debug=Game()
    debug.testing=true
    for seed:UInt64 in [1,2] {
        debug.startRun(seed:seed)
        precondition(debug.parachute && debug.movementSpeed==Pace.maximum)
        debug.tick(3)
        precondition(debug.movementSpeed==Pace.maximum)
        debug.tab=2
        precondition(debug.bag.coins==0 && debug.bag.coinLabel=="∞")
        for (i,power) in PowerUp.allCases.enumerated() {
            debug.buy(i)
            precondition(debug.bag.powerUps.contains(power) && debug.bag.coins==0)
        }
        debug.buy(0)
        debug.bag.coins+=10
        debug.bag.spend(Coop.reviveCost)
        precondition(debug.bag.coins==10 && debug.bag.spendingBalance==Int.max)
        for i in Weapon.catalog.indices {
            debug.equip(i)
            precondition(debug.bag.owns(i) && debug.bag.gun==i && debug.bag.ammo>0)
            let initial=debug.bag.ammo
            for _ in 0...initial {
                debug.cooldown=0;debug.grenade=nil;debug.shoot()
                precondition(debug.cooldown>0 && debug.bag.ammo==initial)
            }
            debug.grenade=nil
        }
        for _ in 0...debug.maxHP {debug.takeHit()}
        precondition(debug.hp==debug.maxHP && debug.mode == .play)
        precondition(!debug.parachute)
        checkBoosterCycle(debug)
        debug.keys.insert("w")
        for (second,speed) in [(0,5),(10,12),(45,5)] {
            debug.pace.elapsed=Float(second)
            debug.pace.movingTime=4
            let origin=debug.pos
            debug.tick(0.05)
            precondition(abs(length(debug.pos-origin)-Float(speed)*0.05)<0.001)
        }
    }
    print("Passed debug unlimited coins, weapon, unlimited ammo, invulnerability, movement and restart checks")
    exit(0)
}
#else
if CommandLine.arguments.contains("--test"){test();exit(0)}
#endif
let app=NSApplication.shared
app.setActivationPolicy(.regular)
guard let gpu=MTLCreateSystemDefaultDevice() else {let alert=NSAlert();alert.messageText="This game requires a Metal GPU.";alert.runModal();exit(1)}
let smoke=CommandLine.arguments.contains("--smoke")
let game=Game()
let sounds=GameSounds()
if !CommandLine.arguments.contains("--smoke") {game.loadSettings(.standard)}
game.playSound=sounds.play
game.selectList(WordList.selected(.standard),defaults:.standard)
game.bestTimes=UserDefaults.standard.array(forKey:Game.scoreKey) as? [Int] ?? []
game.start();game.mode = .intro
let scene=Scene(game,gpu),hud=HUD(game)
let window=NSWindow(contentRect:scene.bounds,styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
window.collectionBehavior.insert(.fullScreenPrimary)
var displayActivity:NSObjectProtocol?
window.acceptsMouseMovedEvents=true
window.title=Tuning.debugGame ? "Spell to Survive Debug":"Spell to Survive"
window.contentMinSize=NSSize(width:780,height:540)
for view:NSView in [scene,hud] {
    view.frame=window.contentView!.bounds
    view.autoresizingMask=[.width,.height]
    window.contentView!.addSubview(view)
}
hud.wantsLayer=true
window.center();window.makeKeyAndOrderFront(nil);window.makeFirstResponder(hud)
app.activate(ignoringOtherApps:true)
let menu=NSMenu(),item=NSMenuItem(),sub=NSMenu()
menu.addItem(item);item.submenu=sub
sub.addItem(withTitle:"Quit Spell to Survive",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
hud.installWordMenu(menu)
app.mainMenu=menu
NotificationCenter.default.addObserver(forName:NSWindow.didResignKeyNotification,object:window,queue:nil){_ in
    guard !smoke else{return}
    hud.releasePointer()
    game.scoped=false
    if game.mode == .play {game.keys.removeAll();if game.coop==nil {game.mode = .pause}}
    sounds.updateMoan(game)
}
NotificationCenter.default.addObserver(forName:NSApplication.willTerminateNotification,object:app,queue:nil){_ in hud.releasePointer()}
NotificationCenter.default.addObserver(forName:NSWindow.willCloseNotification,object:window,queue:nil){_ in hud.releasePointer();app.terminate(nil)}
var last=CACurrentMediaTime()
var frames=0,completedFrames=0
// Let MetalKit pace simulation and presentation together on the display refresh.
final class FrameDriver:NSObject,MTKViewDelegate {
    func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize){}
    func draw(in view:MTKView){drawFrame()}
}
func drawFrame(){
    let now=CACurrentMediaTime()
    if !smoke && !window.isKeyWindow && game.coop==nil && game.mode == .play {game.mode = .pause;game.keys.removeAll()}
    if game.keepDisplayAwake && window.isKeyWindow {
        if displayActivity==nil {
            displayActivity=ProcessInfo.processInfo.beginActivity(options:[.idleDisplaySleepDisabled,.userInitiated],reason:"Playing Spell to Survive")
        }
    } else if let activity=displayActivity {
        ProcessInfo.processInfo.endActivity(activity);displayActivity=nil
    }
    game.tick(smoke ? 1.0/30:Float(min(0.08,now-last)));last=now
    if smoke && (1...5).contains(frames) {
        let choice=Season.allCases[frames%5]
        if frames==1 {hud.handle("settings")}
        let button=hud.menuPanel.items.first{$0.action==choice.action}!.frame
        hud.pauseClick(NSPoint(x:button.midX,y:button.midY))
        precondition(game.seasonChoice==choice)
        if frames==5 {hud.handle("settings")}
    }
    func clickMenu(_ key:String){
        let frame=hud.menuPanel.items.first{$0.action==key}!.frame
        hud.pauseClick(NSPoint(x:frame.midX,y:frame.midY))
    }
    if smoke && frames==15 {
        precondition(game.seasonChoice == .auto && game.season==Season.current)
        print("Automatic season",game.season.rawValue)
        clickMenu("return");precondition(game.mode == .play && game.parachute && game.feet>0)
    }
    if smoke && frames==18 {game.tick(3);hud.handle("9");game.shoot()}
    if smoke && frames==21 {
        precondition(game.bag.gun==7 && game.bag.ammo==2)
        game.bag.coins=8;game.tab=1;hud.handle("b");hud.handle("3");hud.handle("2");hud.handle("9")
        precondition(game.bag.coins==0 && game.bag.rounds[0]==30 && game.bag.ammo==5)
    }
    if smoke && frames==25 {hud.handle("b");hud.handle("2")}
    if smoke && frames==20 {game.explosions=[Explosion(Zombie(P(0,-1)),at:game.time)]}
    if smoke && frames==30 {game.mode = .play;hud.handle("f");precondition(game.scoped);game.aimVertical(1)}
    if smoke && frames==45 {game.aimVertical(-2)}
    if smoke && frames==47 {
        hud.releaseKey("f")
        precondition(!game.scoped && game.scopePitch==0)
    }
    if smoke && frames==49,let line=game.world.lines.first {
        game.pos=line.start;game.ground=line.from;game.jumpHeight=0;game.verticalSpeed=0;game.parachute=false
        game.zip()
    }
    if smoke && frames==83 {
        game.ride=nil;game.ground=0;game.jumpHeight=10;game.verticalSpeed = -3
    }
    if smoke && frames==86 {game.mode = .pause}
    // Exercise dawn, full daylight, sunset and moonlight during the rendering test.
    if smoke && [16,31,52,70].contains(frames) {
        game.time = frames==16 ? 3 : frames==31 ? 75 : frames==52 ? 150 : 225
    }
    sounds.updateMoan(game)
    hud.syncPointer()
    if smoke && frames==86 {precondition(!hud.captured)}
    if smoke && frames==87 {
        let list=game.progress.list, scores=game.bestTimes
        clickMenu("help");precondition(game.helpOpen)
        clickMenu("back");precondition(!game.helpOpen && game.mode == .pause)
        clickMenu("endRun");precondition(game.mode == .intro)
        clickMenu("return");hud.handle("esc")
        clickMenu("restart")
        precondition(game.launchCount==3)
        precondition(game.mode == .play && game.time==0 && game.hp==Tuning.Player.startingHP && game.foes.isEmpty)
        precondition(game.progress.list==list && game.bestTimes==scores)
    }
    if smoke && frames==88 {
        precondition(game.parachute)
        game.tick(3);precondition(game.showingGo)
        precondition(!game.parachute && game.feet==0)
        game.pos=Sewer.covers[0];hud.handle("z")
        precondition(game.ladder != nil)
        game.climbLadder(0.9)
    }
    if smoke && frames==89 {
        game.climbLadder(1)
        precondition(game.ground==Sewer.floor && game.cameraDistance()>0)
        var enemy=Zombie(game.pos+game.forward*5)
        enemy.height=Sewer.floor
        game.foes=[enemy]
        game.shoot()
        precondition(game.foes[0].hp<Zombie.maxHP)
    }
    if smoke && frames==90 {
        game.foes=[];game.ground=Lighthouse.top;game.pos=Lighthouse.center+P(1,3.8)
        game.yaw=0;game.jump()
    }
    if smoke && frames==98 {
        game.ground=0;game.jumpHeight=0;game.verticalSpeed=0
        game.pos=P(16,13.9);game.yaw = .pi
        game.advancePlayer(P(0,0.2),0.02)
    }
    if smoke && frames==124 {
        precondition(game.swimming && game.splash != nil)
        game.advancePlayer(P(0,-0.35),0.02)
    }
    if smoke && frames==132 {precondition(game.climbingOut)}
    if smoke && frames==144 {
        game.time=224
        game.pos=Lighthouse.center+P(0,32)
        game.yaw=0;game.aimVertical(1)
        game.foes=[Zombie(Lighthouse.center+P(3.95,0))]
        game.foes[0].lighthouseWall=P(1,0)
        game.foes[0].height=9
    }
    if smoke && frames>144 && frames<200 {game.time+=0.16}
    if smoke && frames==155 {
        game.pos=P(-152,-48);game.yaw=0;game.levelView()
    }
    if smoke && frames==168 {
        game.pos=game.world.villages[0]+P(1,1);game.yaw=0
    }
    if smoke && frames==160 {
        let team=Coop(hud,host:true)
        game.coop=team;team.running=true;team.members=[0,1,2];team.slots=[1:1,2:2]
        game.pos=P(0,5);game.yaw=0;game.ground=0;game.foes=[]
        let other=Game();other.pos=P(1,2);other.yaw=1.3;other.bag.gun=3
        team.teammates[1]=Teammate(other)
        other.pos=P(-1,2);other.bag.gun=2;team.teammates[2]=Teammate(other)
        team.receive(.death,from:1);game.hp=1;game.takeHit()
        team.update(1,game);game.deathTime=1
    }
    if smoke && frames==168 {game.coop=nil;game.hp=Tuning.Player.startingHP;game.hurt=0}
    if smoke && frames==170 {
        game.pos=game.world.churchCenter+Church.crossing+P(0,19)
        game.yaw=0;game.aimVertical(1)
    }
    if smoke && frames==171 {
        game.pos=game.world.churchCenter+Church.south+P(0,5);game.yaw=0;game.levelView()
    }
    if smoke && frames==172 {
        game.bag.powerUps=Set(PowerUp.allCases)
        game.pos=game.world.mansionCenter+P(21,3);game.yaw = -.pi/2;game.aimVertical(0.3)
    }
    if smoke && frames==173 {
        game.pos=game.world.mansionCenter+P(11,0);game.ground=Mansion.rise
        game.yaw = -.pi/2;game.levelView()
    }
    if smoke && frames==173 {hud.handle("1");game.cooldown=0;game.shoot()}
    if smoke && frames==174 {
        game.pos=P(0,20);game.ground=0;game.yaw = .pi/2
    }
    if smoke && frames==177 {game.ground=Island.bridgeRise}
    if smoke && frames==180 {
        hud.handle("2")
        game.pos=Stadium.center;game.ground=0;game.yaw=0.63;game.levelView()
    }
    if smoke && frames==184 {
        let office=game.world.buildings.first{$0.office}!
        game.time=224;game.pos=office.point(P(4,OfficeLift.halfDepth))
        game.ground=OfficeLift(office,game.time,OfficeLift.halfDepth).height
        game.yaw=atan2(-office.across.x,office.across.y)
    }
    if smoke && (187...190).contains(frames) {
        let office=game.world.buildings.first{$0.office}!
        game.time=[Float(0),0.25,1.5,2.75][frames-187]
        game.foes=[];game.pos=office.point(P(-0.5,OfficeLift.halfDepth));game.ground=0
        game.yaw=atan2(office.across.x,-office.across.y);game.levelView()
    }
    if smoke && frames==191 {
        game.time=225;game.foes=[];game.pos=P(0,-21);game.ground=0;game.yaw=0;game.levelView()
    }
    if smoke && (frames==192 || frames==196) {
        let office=frames==192
        let room=game.world.buildings.first{office ? $0.office && $0.floors>1 : !$0.office}!
        game.pos=room.point(P(0,4));game.yaw=atan2(-room.front.x,room.front.y)
        game.ground=office ? Building.rise:0
    }
    scene.render();hud.aimPoint=scene.aimPoint;hud.targetIndex=scene.targetIndex;hud.needsDisplay=true
    frames+=1
    if smoke && frames==200 {
        game.bag.powerUps=[]
        game.pos=P(0,4);game.ground=0;game.yaw=0;game.mode = .play
        game.hp=1;game.hurt=0;game.foes=[Zombie(game.pos+game.forward)]
    }
    if smoke && frames==210 {precondition(game.showingDeath)}
    if smoke && frames==312 {precondition(game.mode == .dead && !game.showingDeath);precondition(completedFrames>0);print("Completed Metal frames",completedFrames,"samples per pixel",scene.sampleCount);app.terminate(nil)}
}
let driver=FrameDriver()
scene.delegate=driver
scene.preferredFramesPerSecond=60
scene.isPaused=smoke
if smoke {
    // Drive the test independently of display refresh when the window is occluded.
    Timer.scheduledTimer(withTimeInterval:1.0/60,repeats:true){_ in scene.draw()}
}
app.run()
