import Foundation
import simd

// Landscape design coordinates. The renderer and hit testing use the same rectangles.
struct Panel {
    enum Style {case text,button,primary,warning,panel,circle,marker}
    struct Item {
        let frame:CGRect, text:String, action:String, style:Style, color:Int, size:CGFloat
    }
    var items=[Item]()
    let width:CGFloat,height:CGFloat
    var x:CGFloat {width/2}
    var y:CGFloat {height/2}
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
    mutating func layout(_ g:Game,_ review:Review,aim:P?,target:Int?){
        items.removeAll(keepingCapacity:true)
        let mint=Self.mint,gold=Self.gold
        if g.mode == .play {
            play(g,aim:aim,target:target)
            return
        }
        add("",x,y,790,626,"",.panel)
        switch g.mode {
        case .intro,.pause,.dead:
            let dead=g.mode == .dead,paused=g.mode == .pause
            title(dead ? "GAME OVER":paused ? "PAUSED":"SPELL TO SURVIVE",y-251,43,gold)
            if dead {
                title("Survived "+duration(Int(g.time))+"   •   \(g.kills) zombies stopped",y-193)
                title("TOP 5 SURVIVAL TIMES",y-143,17,mint)
                for (i,score) in g.bestTimes.enumerated(){
                    title("#\(i+1)     "+duration(score),y-102+CGFloat(i)*37,23,i==0 ? gold:0xffffff)
                }
            } else {
                title("Move with the left stick. Drag the view to aim.",y-158,23)
                title("Hold Fire to shoot. Tap your weapon to switch.",y-103)
                title("Spell for coins and spend them in Shops.",y-48,21,mint)
                title("Find gold boxes for weapons. Ride zip lines downhill.",y+7)
                title("Best time   "+duration(g.bestTimes.first ?? 0),y+66,22,gold)
            }
            add("List   •   "+g.progress.list.rawValue,x-151,y+151,286,60,"l")
            add("Spelling progress",x+151,y+151,286,60,"p")
            if paused {
                add("Resume",x-151,y+238,286,68,"esc",.primary)
                add("Restart",x+151,y+238,286,68,"restart",.warning)
            } else {
                add(dead ? "Try again":"Start survival",x,y+238,588,68,"return",.primary)
            }
        case .spell,.mystery:
            let box=g.mode == .mystery
            title(box ? "MYSTERY BOX   •   ONE TRY":"SPELL & EARN   •   \(g.reward) coin"+(g.reward==1 ? "":"s"),y-262,27,gold)
            title(g.hint ? "Study   "+g.word.text.uppercased():g.spanish ? "Spanish for “"+g.word.meaning+"”":"Listen and spell the word",y-205,22,mint)
            title(g.answer.uppercased()+"_",y-151,32)
            title(g.note.hasPrefix("Try") ? "Try again for 1 coin":g.note,y-109,17,gold)
            var rows=["qwertyuiop","asdfghjkl","zxcvbnm"]
            if g.spanish {rows.append("áéíóúüñ")}
            for (i,row) in rows.enumerated(){
                for (j,letter) in row.enumerated(){
                    let cx=x+(CGFloat(j)-CGFloat(row.count-1)/2)*70
                    add(String(letter).uppercased(),cx,y-53+CGFloat(i)*60,64,54,String(letter))
                }
            }
            add("⌫",x+310,y+67,72,54,"delete")
            add("Replay",x-290,y+190,126,52," ")
            if !box {
                add("Hint",x-149,y+190,126,52,"1")
                add("Skip",x-8,y+190,126,52,"right")
            }
            add("Check",x+207,y+190,280,52,"return",.primary)
            add(box ? "Give up this box":"Back to island",x,y+259,330,50,"esc")
        case .result:
            title("MYSTERY BOX",y-113,34,gold)
            title(g.note,y-23,23)
            add("Back to island",x,y+100,375,62,"return",.primary)
        case .shop:
            title("SHOPS     •     \(g.bag.coins) coins     •     \(g.hp) HP",y-270,24,gold)
            for (i,label) in ["Health","Ammo & weapons","Skins"].enumerated(){
                add(label,x+CGFloat(i-1)*238,y-212,230,48,"shop\(i)",g.tab==i ? .primary:.button)
            }
            for (i,name) in g.rows.enumerated(){
                var detail=name
                if g.tab==1 {
                    if i==0 {detail="20 rounds   •   4 coins"}
                    else {
                        let gun=Weapon.catalog[i-1]
                        let owned=g.bag.guns & (1<<(i-1)) != 0
                        detail+="   •   \(gun.damage) damage   •   "+(g.bag.gun==i-1 ? "Equipped":owned ? "Equip":"Box only")
                    }
                } else if g.tab==2 {
                    let skin=Skin.catalog[i]
                    detail+="   •   "+skin.detail+"   •   "+(g.bag.suit==i ? "Equipped":g.bag.suits & (1<<i) != 0 ? "Equip":"\(skin.price) coins")
                }
                add(detail,x,y-155+CGFloat(i)*50,700,46,String(i+1))
            }
            add(g.note,x-127,y+260,470,50,"",.text,gold,17)
            add("Back to island",x+243,y+260,219,52,"esc",.primary)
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
        case .play:break
        }
    }
    mutating func play(_ g:Game,aim:P?,target:Int?){
        let mint=Self.mint,gold=Self.gold
        add("\(g.weapon.name)   ×\(g.bag.ammo)   ⇄",116,46,194,56,"tab")
        add("\(g.bag.coins) coins",300,46,148,56,"",.panel,gold)
        add(duration(Int(g.time)),x,46,130,56,"",.panel)
        add("Spell",width-287,46,104,56,"t",.primary)
        add("Shops",width-173,46,104,56,"b")
        add("Pause",width-64,46,94,56,"esc")
        add("",width-86,160,137,137,"",.panel)
        if g.fallingBox != nil {add("Box incoming!",width-86,250,144,34,"",.panel,gold,15)}
        for foe in g.foes {
            radar(foe.pos-g.pos,g,false)
        }
        for i in g.remainingBoxes {
            radar(g.world.crates[i]-g.pos,g,true)
        }
        add("▲",width-86,160,20,20,"",.text,mint,13)
        if g.nearbyBox != nil {add("Open mystery box",x,122,272,54,"x",.primary)}
        else if g.nearbyLine != nil {add("Ride zip line",x,122,272,54,"z",.primary)}
        else if g.parachute {add("Parachute deployed",x,122,246,44,"",.panel,gold)}
        else if let guide=g.nearbyGuide {add(guide.tip,x,122,330,44,"",.panel,mint,16)}
        if g.scoped {add("Level aim",116,125,190,52,"r")}
        if let index=target,g.foes.indices.contains(index){
            add("Zombie   \(g.foes[index].hp)/10 HP",x,height-130,220,42,"",.panel)
        }
        if g.bag.ammo==0 {add("Empty!   Spell for coins",x,height-70,251,50,"t",.primary)}
        let dot=aim ?? .zero
        add("",x+x*CGFloat(dot.x),y+y*CGFloat(dot.y),14,14,"",.marker,0xff233b)
        add("",joystick.x,joystick.y,194,194,"move",.circle)
        add("",joystick.x+CGFloat(g.stick.x)*66,joystick.y-CGFloat(g.stick.y)*66,72,72,"",.circle,mint)
        add("Fire",width-106,height-190,126,126,"fire",.warning)
        add("Jump",width-244,height-154,114,76,"j")
        add(g.scoped ? "Unscope":"Scope",width-242,height-265,124,78,"f",g.scoped ? .primary:.button)
        add("♥   \(g.hp) / \(g.maxHP) HP",width-126,height-56,204,58,"",.panel,0xff8399,22)
    }
    mutating func radar(_ offset:P,_ game:Game,_ box:Bool){
        guard length(offset)<23 else{return}
        let cx=width-86+CGFloat(dot(offset,game.right))*2.6
        let cy=160-CGFloat(dot(offset,game.forward))*2.6
        if box {add("?",cx,cy,20,22,"",.text,Self.gold,17)}
        else {add("",cx,cy,7,7,"",.marker,0xff576c)}
    }
}
