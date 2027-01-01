import Foundation
import CoreGraphics
import simd

// Landscape design coordinates. The renderer and hit testing use the same rectangles.
struct Panel {
    enum Style {case text,button,primary,warning,panel,circle,marker,meter}
    struct Item {
        let frame:CGRect, text:String, action:String, style:Style, color:Int, size:CGFloat
    }
    var items=[Item]()
    private(set) var shownMode:Mode?
    private(set) var shownTab:Int?
    private var shownSummary=false
    private var shownReconnect=false
    private var shownHelp=false,shownBestTimes=false
    private(set) var shownSettings:Bool?
    // A second touch can arrive after a state change but before redraw.
    func acceptsTouches(for game:Game)->Bool {
        shownSummary==game.teamSummary && shownReconnect==(game.coop?.reconnecting==true) && shownMode==game.mode && shownBestTimes==game.bestTimesOpen && shownHelp==game.helpOpen && shownSettings==game.settingsOpen &&
            (game.mode != .shop || shownTab==game.tab)
    }
    let width:CGFloat,height:CGFloat
    var x:CGFloat {width/2}
    var y:CGFloat {height/2}
    var radarFrame:CGRect {CGRect(x:17.5,y:91.5,width:137,height:137)}
    var joystick:CGPoint {CGPoint(x:130,y:height-147)}
    static let mint=0x79efbc,gold=0xffd05a
    func hit(_ p:CGPoint)->String? {
        items.last{!$0.action.isEmpty && $0.frame.contains(p)}?.action
    }
    mutating func add(_ text:String,_ cx:CGFloat,_ cy:CGFloat,_ w:CGFloat,_ h:CGFloat=48,
                      _ action:String="",_ style:Style = .button,_ color:Int=0xffffff,_ size:CGFloat=18){
        let rect=CGRect(x:cx-w/2,y:cy-h/2,width:w,height:h)
        items.append(Item(frame:rect,text:text,action:action,style:style,color:color,size:size))
    }
    mutating func title(_ text:String,_ cy:CGFloat,_ size:CGFloat=20,_ color:Int=0xffffff){
        add(text,x,cy,740,44,"",.text,color,size)
    }
    func duration(_ seconds:Int)->String {String(format:"%02d:%02d",seconds/60,seconds%60)}
    mutating func teamResults(_ g:Game){
        title("TEAM RUN COMPLETE",y-135,32,Self.gold)
        title("Survived "+duration(Int(g.time))+"   •   \(g.kills) zombies stopped",y-56)
        title(g.runSummary,y+2,19,Self.mint)
        add("Back to title",x,y+105,330,56,"back",.primary)
    }
    mutating func leaderboard(_ g:Game){
        title("BEST TIMES",y-153,32,Self.gold)
        title("Top 5 survival times on this device",y-112,17,Self.mint)
        if g.bestTimes.isEmpty {title("Finish a game to record your first time.",y,19)}
        for (i,score) in g.bestTimes.prefix(5).enumerated(){
            let row=y-68+CGFloat(i)*37
            let color=i==0 ? Self.gold:0xffffff
            add("#"+String(i+1),x-83,row,70,32,"",.text,color,21)
            add(duration(score),x+43,row,150,32,"",.text,color,22)
        }
        add("Back to main menu",x,y+140,310,48,"back",.primary)
    }
    mutating func settings(_ g:Game){
        title("SETTINGS",y-156,32,Self.gold)
        title("Difficulty  •  Up to "+String(g.difficulty.cap)+" zombies",y-112,16,Self.mint)
        for (i,d) in Game.Difficulty.allCases.enumerated(){
            add(d.rawValue,x+CGFloat(i-1)*180,y-73,172,44,d.rawValue,g.difficulty==d ? .primary:.button)
        }
        title("Season",y-28,16,Self.mint)
        for (i,c) in Season.allCases.enumerated(){
            add(c.title(g),x+CGFloat(i-2)*112,y+11,106,44,c.action,g.seasonChoice==c ? .primary:.button,0xffffff,14)
        }
        add("Word length   "+(g.showLength ? "On":"Off"),x-140,y+74,272,48,"length",g.showLength ? .primary:.button)
        add("Sound effects   "+(g.effects ? "On":"Off"),x+140,y+74,272,48,"effects",g.effects ? .primary:.button)
        add("Done",x,y+143,280,48,"settings",.primary)
    }
    // Shared by the Mac and iPad HUDs. Keep the same slot order on every screen.
    mutating func teamHealth(_ team:Coop,top:CGFloat,horizontal:Bool=false){
        let slots=team.health.keys.sorted()
        for (row,slot) in slots.enumerated(){
            let cx:CGFloat=horizontal ? x+(CGFloat(row)-CGFloat(slots.count-1)/2)*178:width-102
            let cy=top+19+(horizontal ? 0:CGFloat(row)*41)
            let tint=team.colour(slot),hp=team.health[slot] ?? 0
            let name="P"+String(slot+1)+(team.player==slot ? " • You":"")
            add("",cx,cy,172,38,"",.panel)
            add(name,cx-44,cy-4,80,22,"",.text,tint,15)
            add(hp==0 ? "DOWN":"\(hp) HP",cx+44,cy-4,76,22,"",.text,hp==0 ? 0xff9090:0xffffff,15)
            add("",cx,cy+10,148,5,"",.meter,0x40546a)
            if hp>0 {
                let fill=148*CGFloat(hp)/CGFloat(Tuning.Player.maxHP)
                add("",cx-74+fill/2,cy+10,fill,5,"",.meter,tint)
            }
        }
    }
    mutating func layout(_ g:Game,_ review:Review,aim:P?,target:Int?){
        shownSummary=g.teamSummary
        shownBestTimes=g.bestTimesOpen;shownHelp=g.helpOpen;shownMode=g.mode;shownTab=g.tab;shownSettings=g.settingsOpen
        items.removeAll(keepingCapacity:true)
        let mint=Self.mint,gold=Self.gold
        shownReconnect=g.coop?.reconnecting==true
        if shownReconnect {
            add("",x,y,570,232,"",.panel)
            title("Reconnecting…",y-65,30,gold)
            title("The game will continue when everyone is back.",y-12,19,mint)
            add(g.endRunLabel,x,y+58,260,54,"endRun",.warning)
            return
        }
        if g.mode == .play {
            if g.launchCount>0 {
                add(String(g.launchCount),x,y-90,110,104,"",.panel,gold,76)
                add("Pause",width-64,46,94,56,"esc")
                add("",joystick.x,joystick.y,194,194,"move",.circle)
                add("",joystick.x+CGFloat(g.stick.x)*66,joystick.y-CGFloat(g.stick.y)*66,72,72,"",.circle,mint)
                return
            }
            play(g,aim:aim,target:target)
            if let team=g.coop {teamHealth(team,top:88)}
            return
        }
        if g.mode == .map {
            if let team=g.coop {teamHealth(team,top:66)}
            title("ISLAND MAP    •    N ↑",26,22,mint)
            add("Back to island",x,height-31,200,48,"m",.primary)
            return
        }
        let startMenu=g.mode == .intro && g.coop==nil && !g.settingsOpen
        add("",x,y,790,startMenu ? 508:626,"",.panel)
        if let team=g.coop,team.running {teamHealth(team,top:6,horizontal:true)}
        if g.teamSummary {teamResults(g);return}
        if g.bestTimesOpen {leaderboard(g);return}
        if g.settingsOpen {settings(g);return}
        if g.helpOpen {
            title("HELP",y-245,40,gold)
            let lines=["Move with the left stick. Drag the view to aim.",
                       "Hold Fire to shoot. Tap your weapon to switch.",
                       "Tap the radar to see the island map.",
                       "Look for gold question marks to find mystery boxes.",
                       "Spell for coins and spend them in Shops.",
                       g.coop==nil ? "Spelling and shopping pause the game.":"Shops stay live. Pause stops the game for everyone.",
                       g.coop==nil ? "Tap Skip to move to another word.":"Everyone must finish or skip five words to resume."]
            for (i,line) in lines.enumerated(){title(line,y-164+CGFloat(i)*52,21,i>=4 ? mint:0xffffff)}
            add("Back to pause",x,y+238,360,62,"back",.primary)
            return
        }
        switch g.mode {
        case .intro,.pause,.dead:
            let dead=g.mode == .dead,paused=g.mode == .pause
            title(dead ? "GAME OVER":paused ? "PAUSED":"SPELL TO SURVIVE",y-(startMenu ? 190:251),43,gold)
            if let team=g.coop {
                if paused {
                    title("Paused for the team",y-150,24,mint)
                    add("Resume",x,y-57,400,62,"esc",.primary)
                    add("Help",x,y+27,400,62,"help")
                    add(g.endRunLabel,x,y+111,400,62,"endRun",.warning)
                } else {
                    title(team.status,y-55,24,mint)
                    if team.host && team.count>1 {add("Start together",x,y+70,400,62,"return",.primary)}
                    add("Cancel",x,y+158,400,60,"esc")
                }
                return
            }
            if dead {
                title("Survived "+duration(Int(g.time))+"   •   \(g.kills) zombies stopped",y-193)
                title(g.runSummary,y-150,19,mint)
                title("TOP 5 SURVIVAL TIMES",y-106,16,gold)
                for (i,score) in g.bestTimes.enumerated(){
                    title("#\(i+1)     "+duration(score),y-73+CGFloat(i)*30,20,i==0 ? gold:0xffffff)
                }
            } else if paused {
                add("Resume",x,y-146,588,68,"esc",.primary)
                add("Help",x-151,y-52,286,60,"help")
                add("Settings",x+151,y-52,286,60,"settings")
            } else {
                title(g.lanNote,y-140,16,gold)
                add("Host LAN",x-151,y-92,286,60,"h")
                add("Join LAN",x+151,y-92,286,60,"j")
                add("Settings",x-151,y,286,60,"settings")
                add("Best Times",x+151,y,286,60,"bestTimes",.button,gold)
            }
            let listY=y+(paused ? 36:startMenu ? 92:151)
            add("List   •   "+g.progress.list.rawValue,x-151,listY,286,60,"l")
            add("Spelling progress",x+151,listY,286,60,"p")
            if paused {
                add(g.endRunLabel,x-151,y+158,286,68,"endRun",.warning)
                add("Restart",x+151,y+158,286,68,"restart",.warning)
            } else {
                if !dead {
                    add("Practice",x-151,y+184,286,68,"practice")
                    add("Start survival",x+151,y+184,286,68,"return",.primary)
                } else if g.offerAssist {
                    add("Try slower spawns",x-151,y+238,286,68,"assist")
                    add("Try again",x+151,y+238,286,68,"return",.primary)
                } else {add("Try again",x,y+238,588,68,"return",.primary)}
            }
        case .boxWait:
            title("MYSTERY BOX",y-90,36,gold)
            title(g.coop?.boxMessage ?? "",y,26,mint)
            title("The island is paused for everyone.",y+65,20)
        case .spell,.mystery:
            if let team=g.coop,team.waiting || team.countdown>0 {title(team.progress,y,26,mint);return}
            let box=g.mode == .mystery
            if g.practicing {title("PRACTICE   •   "+g.accuracy,y-262,23,gold)}
            else {title(box ? "ONE TRY   •   WEAPON OR 10 COINS":"SPELL & EARN   •   \(g.reward) coin"+(g.reward==1 ? "":"s")+"   •   "+g.streakLabel,y-262,box ? 27:21,gold)}
            title(g.hint ? "Study   "+g.word.text.uppercased():g.spanish ? "Spanish for “"+g.word.meaning+"”":"Listen and spell the word",y-205,22,mint)
            let letters=g.answerDisplay
            let spacing=min(42,730/CGFloat(max(1,letters.count)))
            for (i,ch) in letters.enumerated(){
                let offset=CGFloat(i)-CGFloat(letters.count-1)/2
                add(String(ch),x+offset*spacing,y-151,spacing,44,"",.text,0xffffff,min(32,spacing*0.84))
            }
            title(g.note.hasPrefix("Try") ? (g.practicing ? "Try again":g.retryLabel):g.note,y-109,17,gold)
            let rows=["qwertyuiop",g.spanish ? "asdfghjklñ":"asdfghjkl","zxcvbnm"]
            let pitch:CGFloat=g.spanish ? 74:70
            let keyHeight:CGFloat=g.spanish ? 62:54
            let rowSpacing:CGFloat=g.spanish ? 70:60
            for (i,row) in rows.enumerated(){
                for (j,letter) in row.enumerated(){
                    let cx=x+(CGFloat(j)-CGFloat(row.count-1)/2)*pitch
                    add(String(letter).uppercased(),cx,y-53+CGFloat(i)*rowSpacing,pitch-6,keyHeight,String(letter))
                }
            }
            if g.spanish {
                add("Accent",x-314.5,y+87,105,62,"tab",.button,mint)
                add("⌫",x+314.5,y+87,105,62,"delete",.button,0xffffff,24)
                title("Tap Accent after a vowel or N   •   Tap twice for Ü",y+139,16,mint)
            } else {
                add("⌫",x+310,y+67,72,54,"delete")
            }
            add("Replay",x-290,y+190,126,52," ")
            if !box {
                add("Hint",x-149,y+190,126,52,"1")
                add("Skip",x-8,y+190,126,52,"right")
            }
            add("Check",x+207,y+190,280,52,"return",.primary)
            if !box,let team=g.coop {title(team.progress,y+259,21,mint);return}
            add(box ? "Give up this box":g.practicing ? "Back to title":"Back to island",x,y+259,330,50,"esc")
        case .result:
            title("MYSTERY BOX",y-113,34,gold)
            title(g.note,y-23,23)
            add("Back to island",x,y+100,375,62,"return",.primary)
        case .shop:
            let paused=g.coop?.shopping==true
            if g.downed {
                title("You need a teammate to revive you",y-50,24,gold)
                add("Done",x,y+50,240,52,"return",.primary)
                return
            }
            title((paused ? "SHOPS   •   PAUSED":g.coop==nil ? "SHOPS":"SHOPS   •   LIVE")+"     •     \(g.bag.coinLabel) coins     •     \(g.hp) HP",y-270,24,gold)
            for (i,label) in ["Health","Ammo","Power-ups"].enumerated(){
                add(label,x+CGFloat(i-1)*238,y-212,230,48,"shop\(i)",g.tab==i ? .primary:.button)
            }
            for (i,name) in g.rows.enumerated(){
                var detail=name
                if g.tab==1 {
                    let item=Weapon.catalog[i]
                    let stock=g.bag.owns(i) ? "\(g.bag.rounds[i]) left":"Locked"
                    let row="\(i+2)    \(name)    •    \(stock)    •    +\(item.pack) for \(item.price) coins"
                    add(row,x,y-155+CGFloat(i)*50,700,46,String(i+2),g.bag.gun==i ? .primary:.button)
                    continue
                } else if g.tab==2 {
                    let power=PowerUp.allCases[i],active=g.bag.powerUps.contains(power)
                    detail+="   •   "+power.info.detail+"   •   "+(active ? "Active":"\(power.info.price) coins")
                    add(detail,x,y-155+CGFloat(i)*50,700,46,active ? "":String(i+1),active ? .panel:.button,active ? mint:0xffffff)
                    continue
                }
                if g.tab==0 {detail="\(i+1)    "+detail}
                add(detail,x,y-155+CGFloat(i)*50,700,46,String(i+1))
            }
            if g.tab==2 {
                add("\(g.bag.powerUps.count) of \(PowerUp.allCases.count) active   •   Keep every purchase this round",x,y+198,700,40,"",.text,mint,16)
            }
            add(g.note,x-127,y+260,470,50,"",.text,gold,17)
            add(paused ? "Done":"Back to island",x+243,y+260,219,52,paused ? "return":"esc",.primary)
        case .review:
            title("SPELLING PROGRESS   •   \(review.completed)/\(review.available)",y-268,26,gold)
            add("Filter   •   "+review.filters[review.filter],x-152,y-206,360,50,"down")
            add("Share CSV",x+194,y-206,270,50,"share")
            let columns:[CGFloat]=[-238,-49,81,193,303]
            for (i,s) in ["Word","No hint","Hint","Total","Misses"].enumerated(){
                add(s,x+columns[i],y-146,110,34,"",.text,mint,17)
            }
            for (i,w) in review.words.dropFirst(review.page*review.perPage).prefix(review.perPage).enumerated(){
                let r=g.progress[w]
                for (j,s) in [w,String(r.independent),String(r.assisted),String(r.total),String(r.mistakes)].enumerated(){
                    add(s,x+columns[j],y-106+CGFloat(i)*36,j==0 ? 225:96,32,"",.text)
                }
            }
            title("Page \(review.page+1) of \(review.pages)",y+209,16,mint)
            add("Previous",x-241,y+261,200,50,"left")
            add("Next",x,y+261,200,50,"right")
            add("Done",x+241,y+261,200,50,"esc",.primary)
        case .play,.map:break
        }
    }
    mutating func play(_ g:Game,aim:P?,target:Int?){
        let mint=Self.mint,gold=Self.gold
        add(g.bag.usingBat ? "Baseball bat   ⇄":"\(g.weapon.name)   ×\(g.bag.ammo)   ⇄",116,46,194,56,"tab")
        add("\(g.bag.coinLabel) coins",300,46,148,56,"",.panel,gold)
        add(duration(Int(g.time)),x,46,130,56,"",.panel)
        add("Spell",width-287,46,104,56,"t",.primary)
        add("Pause",width-64,46,94,56,"esc")
        if g.downed {
            add("Down • Waiting for a teammate to revive you",x,130,510,62,"",.panel,gold,20)
            return
        }
        if g.showingGo {add("GO!",x,y-90,142,70,"",.panel,mint,42)}
        if g.rearDanger {add("▼  Zombie behind!",x,height-201,214,42,"",.panel,0xff9292,18)}
        add("Shops",width-173,46,104,56,"b")
        if let label=g.coop?.reviveLabel {
            let enabled=g.bag.coins>=Coop.reviveCost && g.coop?.buyingRevive==false
            add(label,x,189,304,56,enabled ? "v":"",enabled ? .primary:.panel,gold)
        }
        if g.fallingBox != nil {add("Box incoming!",radarFrame.midX,radarFrame.maxY+25,144,34,"",.panel,gold,15)}
        if g.nearbyCover != nil {add(g.ladderAction,x,122,272,54,"z",.primary)}
        else if g.nearbyBox != nil {add("Open mystery box",x,122,272,54,"x",.primary)}
        else if g.nearbyLine != nil {add("Ride zip line",x,122,272,54,"z",.primary)}
        else if g.parachute {add(g.flightStatus ?? "Parachute deployed",x,122,246,44,"",.panel,gold)}
        else if let guide=g.nearbyGuide {add(guide.tip,x,122,330,44,"",.panel,mint,16)}
        if g.scoped {add("Level aim",radarFrame.midX,radarFrame.maxY+(g.fallingBox==nil ? 38:82),138,52,"r")}
        if let index=target,g.foes.indices.contains(index){
            add("Zombie   \(g.foes[index].hp)/\(Zombie.maxHP) HP",x,height-130,220,42,"",.panel)
        }
        if g.bag.empty {add("Empty!   Equip bat",x,height-70,251,50,"1",.primary)}
        if let dot=aim {
            add("",x+x*CGFloat(dot.x),y+y*CGFloat(dot.y),14,14,"",.marker,0xff233b)
        }
        add("",joystick.x,joystick.y,194,194,"move",.circle)
        add("",joystick.x+CGFloat(g.stick.x)*66,joystick.y-CGFloat(g.stick.y)*66,72,72,"",.circle,mint)
        add(g.bag.usingBat ? "Swing":g.bag.gun==Weapon.grenadeIndex ? "Throw":"Fire",width-106,height-190,126,126,"fire",.warning)
        add(g.canFly ? "Fly":"Jump",width-244,height-154,114,76,"j")
        if let status=g.shieldStatus {
            add(status,width-98,height-286,146,40,"",.panel,gold,15)
        }
        if g.bag.canScope {add(g.scoped ? "Unscope":"Scope",width-242,height-265,124,78,"f",g.scoped ? .primary:.button)}
        add("♥   \(g.hp) / \(g.maxHP) HP",width-126,height-56,204,58,"",.panel,0xff8399,22)
    }
}

// Radar rotates around the player. The island overview keeps north at the top.
extension Game {
    func drawIslandMap(_ ctx:CGContext,in bounds:CGRect){
        let size=min(bounds.width-32,bounds.height-126)
        guard size>0 else{return}
        drawRadar(ctx,in:CGRect(x:bounds.midX-size/2,y:bounds.midY-size/2-7,width:size,height:size),overview:true)
    }
    func drawRadar(_ ctx:CGContext,in frame:CGRect,overview:Bool=false){
        ctx.saveGState()
        defer {ctx.restoreGState()}
        let border=CGPath(roundedRect:frame,cornerWidth:14,cornerHeight:14,transform:nil)
        func ink(_ rgb:Int)->CGColor {
            CGColor(red:CGFloat(rgb>>16)/255,green:CGFloat((rgb>>8)&255)/255,blue:CGFloat(rgb&255)/255,alpha:1)
        }
        let deep=ink(0x0c2135),water=ink(0x1e7195),land=ink(0x173c40),cream=ink(0xffe6ab)
        if !overview {
            // Paint the rim before clipping so it stays outside the rotating map.
            ctx.addPath(border);ctx.setStrokeColor(deep);ctx.setLineWidth(8);ctx.strokePath()
            ctx.addPath(border);ctx.setStrokeColor(ink(Panel.mint));ctx.setLineWidth(4);ctx.strokePath()
        }
        ctx.addPath(border);ctx.clip()
        let scale=frame.width/(overview ? 560:56)
        let symbol:CGFloat=overview ? 2.5:1
        let tunnels=underground && !overview
        let r=right,f=forward
        func screen(_ p:P)->CGPoint {
            if overview {return CGPoint(x:CGFloat(p.x)/symbol,y:CGFloat(p.y)/symbol)}
            let d=p-pos
            return CGPoint(x:CGFloat(dot(d,r)),y:CGFloat(-dot(d,f)))
        }
        func square(_ p:P,_ w:Float,_ h:Float)->CGRect{
            CGRect(x:CGFloat(p.x-w/2),y:CGFloat(p.y-h/2),width:CGFloat(w),height:CGFloat(h))
        }
        ctx.translateBy(x:frame.midX,y:frame.midY)
        ctx.scaleBy(x:scale,y:scale)
        ctx.saveGState()
        if !overview {
            ctx.rotate(by:-CGFloat(yaw))
            ctx.translateBy(x:-CGFloat(pos.x),y:-CGFloat(pos.y))
        }
        ctx.setFillColor(water)
        ctx.fill(overview ? square(.zero,560,560):square(pos,84,84))
        // Clip roads to the actual shoreline and use the same river tiles as terrain.
        let island=CGMutablePath()
        for i in 0..<128 {
            let a=Float(i)*Float.pi/64
            let dir=P(sin(a),cos(a)),p=dir*world.shore(dir)
            let q=CGPoint(x:CGFloat(p.x),y:CGFloat(p.y))
            if i==0 {island.move(to:q)} else {island.addLine(to:q)}
        }
        island.closeSubpath()
        ctx.setFillColor(land);ctx.addPath(island);ctx.fillPath()
        ctx.saveGState()
        ctx.addPath(island);ctx.clip()
        let roads=CGMutablePath()
        for p in world.streets where overview || length_squared(p-pos)<44*44 {
            let size=world.streetSize(at:p)
            roads.addRect(square(p,size.x,size.y))
        }
        ctx.setFillColor(ink(0x43596a));ctx.addPath(roads);ctx.fillPath()
        ctx.setFillColor(water)
        if overview || abs(pos.y-20)<52 {
            // Fill one continuous channel. Separate antialiased tiles leave seams
            // at fractional map scales, especially when the radar rotates.
            let river=CGMutablePath()
            river.addRect(square(P(0,20),532,12))
            var start:Float?
            for i in -66...67 {
                let x=Float(i)*4
                if i<=66 && world.inRiver(P(x,28)) {
                    if start==nil {start=x-2}
                } else if let left=start {
                    river.addRect(CGRect(x:CGFloat(left),y:10,width:CGFloat(x-2-left),height:20))
                    start=nil
                }
            }
            ctx.addPath(river);ctx.fillPath()
        }
        ctx.restoreGState()
        for x in Island.bridgeX {
            let p=P(x,20),span=2*Island.bridgeHalfSpan(x)+1
            ctx.setFillColor(cream);ctx.fill(square(p,6.8,span))
            ctx.setFillColor(ink(0xab724a));ctx.fill(square(p,4.9,span))
        }
        let pier=P(0,Island.pierEnd-Island.pierLength/2)
        ctx.setFillColor(cream);ctx.fill(square(pier,3.6,Island.pierLength))
        for dock in world.docks {ctx.fill(square(dock-P(9,0),18,5))}
        ctx.setFillColor(ink(0x279956))
        ctx.fill(square(Stadium.center,32,48))
        ctx.setFillColor(cream)
        ctx.fill(square(Stadium.center,28,0.6))
        for end:Float in [-1,1] {
            for line:Float in [11.2,20] {ctx.fill(square(Stadium.center+P(0,end*line),28,0.5))}
        }
        for stand in Stadium.stands {
            ctx.setFillColor(ink(stand.offset.x<0 ? 0xd73c48:0x2560bf))
            ctx.fill(square(Stadium.center+stand.offset,stand.size.x,stand.size.y))
        }
        let tower=ink(0x7994ad),cottage=ink(0xc28e6b),door=ink(0x9affd4)
        for b in world.buildings where overview || length_squared(b.center-pos)<49*49 {
            if b.use == .church {
                ctx.setFillColor(ink(0x365168))
                ctx.fill(square(b.center,20,10))
                let tower=b.center+Church.crossing
                ctx.fill(square(tower,8,18))
                ctx.setFillColor(cream)
                ctx.fill(square(tower,1.5,8))
                ctx.fill(square(tower-P(0,1.5),6,1.5))
                ctx.setFillColor(door)
                ctx.fill(square(b.center+Church.east,1.2,3.6))
                ctx.fill(square(b.center+Church.south,3.6,1.2))
                continue
            }
            let rect=square(b.center,2*b.halfWidth,2*b.halfDepth)
            switch b.use {
            case .warehouse:ctx.setFillColor(ink(0xeaa32b))
            case .shop:ctx.setFillColor(ink(0x137668))
            default:ctx.setFillColor(b.floors==1 ? cottage:tower)
            }
            ctx.fill(rect)
            ctx.setStrokeColor(deep);ctx.setLineWidth(0.55);ctx.stroke(rect)
            ctx.setFillColor(door)
            for end in b.doorEnds {
                ctx.fill(square(b.point(P(0,end*b.halfDepth)),b.front.x==0 ? 3.6:1.2,b.front.x==0 ? 1.2:3.6))
            }
        }
        if tunnels {
            ctx.setFillColor(deep);ctx.fill(square(pos,84,84))
            ctx.setFillColor(ink(0x477d81))
            for cell in Sewer.cells {ctx.fill(square(cell,4.1,4.1))}
        }
        ctx.restoreGState()
        ctx.scaleBy(x:symbol,y:symbol)
        func disc(_ p:CGPoint,_ size:CGFloat,_ c:CGColor){
            ctx.setFillColor(c)
            ctx.fillEllipse(in:CGRect(x:p.x-size,y:p.y-size,width:size*2,height:size*2))
        }
        func icon(_ at:P,_ kind:String){
            let p=screen(at)
            guard overview || max(abs(p.x),abs(p.y))<30 else{return}
            ctx.saveGState();defer{ctx.restoreGState()}
            ctx.translateBy(x:p.x,y:p.y)
            disc(.zero,3.25,deep)
            func bar(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ color:CGColor){
                ctx.setFillColor(color);ctx.fill(CGRect(x:x,y:y,width:w,height:h))
            }
            switch kind {
            case "fountain":
                disc(.zero,2.35,ink(0x66dcff));disc(.zero,1.55,water);disc(.zero,0.75,cream)
            case "market":
                bar(-1.8,-1,3.6,3,cream);bar(-1,0,2,2,deep)
                bar(-2.4,-1.8,4.8,1.5,ink(0xff765c))
                for x:CGFloat in [-1.5,0.65] {bar(x,-1.8,0.85,1.5,cream)}
            case "beacon":
                bar(-1,-1.65,2,4,cream);bar(-1,-0.1,2,1,ink(0xf64c45))
                bar(-1.8,-1.95,3.6,1.25,ink(0xffc445))
            case "pier":
                bar(-0.35,-2.2,0.7,4.2,cream);bar(-1.55,-1.15,3.1,0.65,cream)
                bar(-2,0.65,4,0.75,cream)
            default:
                ctx.rotate(by:.pi/4);bar(-1.55,-1.55,3.1,3.1,ink(0xd9a3ff))
            }
        }
        if !tunnels {
            icon(Lighthouse.center,"beacon");icon(pier,"pier")
            for side:Float in [-1,1] {icon(P(side*10,0),"fountain")}
            for v in world.villages {icon(v,"market")}
            for (p,_) in world.relics {icon(p,"relic")}
            for i in remainingBoxes {
                let p=screen(world.crates[i])
                disc(p,2.85,deep)
                ctx.setStrokeColor(ink(0xffcf42));ctx.setLineWidth(0.86);ctx.setLineCap(.round)
                ctx.move(to:CGPoint(x:p.x-1,y:p.y-1))
                ctx.addCurve(to:CGPoint(x:p.x,y:p.y+0.45),control1:CGPoint(x:p.x-0.6,y:p.y-3.3),control2:CGPoint(x:p.x+2.8,y:p.y-1.4))
                ctx.strokePath()
                disc(CGPoint(x:p.x,y:p.y+1.6),0.46,ink(0xffcf42))
            }
        }
        if let team=coop {
            for (id,mate) in team.teammates where mate.underground==underground {
                let p=screen(mate.pos)
                let slot=team.slot(id)
                disc(p,3.5,deep);disc(p,2.8,ink(team.colour(slot)))
                if team.fallen[slot] != nil {disc(p,1.45,deep)}
            }
        }
        let red=ink(0xff4858)
        for z in foes where z.underground==underground {
            let p=screen(z.pos)
            disc(p,1.99,deep);disc(p,1.49,red)
        }
        for c in Sewer.covers {
            let p=screen(c)
            disc(p,2.15,ink(0xffba42));disc(p,1.35,deep)
        }
        if !overview {
            // Match the rotating map, keeping the letter upright on every heading.
            let north=P(-r.y,f.y)
            let edge=north*(23/max(abs(north.x),abs(north.y)))
            ctx.saveGState()
            ctx.translateBy(x:CGFloat(edge.x),y:CGFloat(edge.y))
            disc(.zero,3.55,deep)
            ctx.setStrokeColor(cream);ctx.setLineWidth(0.7);ctx.setLineJoin(.round)
            ctx.move(to:CGPoint(x:-1.18,y:1.55))
            ctx.addLine(to:CGPoint(x:-1.18,y:-1.55))
            ctx.addLine(to:CGPoint(x:1.18,y:1.55))
            ctx.addLine(to:CGPoint(x:1.18,y:-1.55))
            ctx.strokePath()
            ctx.rotate(by:-CGFloat(yaw))
            ctx.setFillColor(cream)
            ctx.move(to:CGPoint(x:0,y:-4.65))
            ctx.addLine(to:CGPoint(x:-1.28,y:-2.65))
            ctx.addLine(to:CGPoint(x:1.28,y:-2.65))
            ctx.closePath();ctx.fillPath()
            ctx.restoreGState()
        }
        let ownColour=coop.map{ink($0.colour($0.player))} ?? door
        if overview {
            let player=screen(pos)
            ctx.translateBy(x:player.x,y:player.y)
            ctx.rotate(by:CGFloat(yaw))
            // Use uptime because the simulation clock pauses while the map is open.
            let phase=CGFloat(ProcessInfo.processInfo.systemUptime.truncatingRemainder(dividingBy:1.6)/1.6)
            let radius=4.4+phase*3.8
            ctx.saveGState()
            ctx.setAlpha(0.9*(1-phase))
            ctx.setStrokeColor(ownColour);ctx.setLineWidth(0.65)
            ctx.strokeEllipse(in:CGRect(x:-radius,y:-radius,width:2*radius,height:2*radius))
            ctx.restoreGState()
            disc(.zero,4.1,deep)
            ctx.setStrokeColor(ownColour);ctx.setLineWidth(0.38)
            ctx.strokeEllipse(in:CGRect(x:-4,y:-4,width:8,height:8))
        }
        ctx.move(to:CGPoint(x:0,y:-3.25));ctx.addLine(to:CGPoint(x:2.72,y:2.45))
        ctx.addLine(to:CGPoint(x:0,y:1.54));ctx.addLine(to:CGPoint(x:-2.72,y:2.45));ctx.closePath()
        ctx.setStrokeColor(deep);ctx.setFillColor(ownColour);ctx.setLineWidth(0.64);ctx.drawPath(using:.fillStroke)
    }
}
