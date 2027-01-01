import Foundation
import simd

// A contact keeps its original role while moving across other controls.
final class TouchControls {
    private var moveID:Int?, lookID:Int?, fireID:Int?
    private var previous=CGPoint.zero
    static let radius:CGFloat=66
    func begin(_ id:Int,action:String,point:CGPoint,origin:CGPoint,game:Game){
        guard game.coop?.reconnecting != true,!game.downed,game.mode == .play else{return}
        switch action {
        case "move" where moveID==nil:
            moveID=id;move(id,point:point,origin:origin,game:game)
        case "look" where lookID==nil:lookID=id;previous=point
        case "fire" where fireID==nil:
            fireID=id;game.beginFire()
        default:break
        }
    }
    func move(_ id:Int,point:CGPoint,origin:CGPoint,game:Game){
        guard game.coop?.reconnecting != true,!game.downed,game.mode == .play else{return}
        if id==moveID {
            let delta=P(Float(point.x-origin.x),Float(origin.y-point.y))/Float(Self.radius)
            let magnitude=length(delta)
            game.stick=magnitude<0.12 ? .zero:delta/max(1,magnitude)
        } else if id==lookID {
            game.swipe(Float(point.x-previous.x),vertical:Float(previous.y-point.y))
            previous=point
        }
    }
    func end(_ id:Int,game:Game){
        if id==moveID {moveID=nil;game.stick = .zero}
        if id==lookID {lookID=nil}
        if id==fireID {fireID=nil;game.keys.remove(" ")}
    }
    func clear(_ game:Game){
        moveID=nil;lookID=nil;fireID=nil
        game.stick = .zero;game.keys.remove(" ")
    }
}

#if os(macOS)
func testTouchControls(){
    let game=Game(),touch=TouchControls()
    game.testing=true;game.start();game.scoped=true
    for (id,action) in ["move","look","fire"].enumerated(){
        touch.begin(id,action:action,point:.zero,origin:.zero,game:game)
    }
    touch.move(0,point:CGPoint(x:100,y:-100),origin:.zero,game:game)
    touch.move(1,point:CGPoint(x:50,y:-70),origin:.zero,game:game)
    precondition(abs(length(game.stick)-1)<0.001 && game.stick.y>0)
    precondition(game.yaw>0 && game.scopePitch>0 && game.bag.ammo==9)
    touch.end(0,game:game)
    precondition(game.stick == .zero && game.keys.contains(" "))
    touch.clear(game)
    precondition(game.keys.isEmpty)
    print("Passed simultaneous touch movement, aim, fire and cancellation checks")
}
#endif

#if os(macOS)
func testPanel(){
    let g=Game(),review=Review()
    g.testing=true;g.start()
    var panel=Panel(width:940,height:680)
    for mode in [Mode.intro,.play,.spell,.mystery,.result,.shop,.pause,.dead,.review] {
        g.mode=mode
        for tab in 0...2 {
            g.settingsOpen=(mode == .intro || mode == .pause) && tab==1
            if mode == .spell || mode == .mystery,
               let list=WordList.allCases.first(where:{$0.spanish == (tab==1)}) {
                g.progress=ProgressLog(list:list)
            }
            g.tab=tab
            panel.layout(g,review,aim:nil,target:nil)
            precondition(panel.acceptsTouches(for:g))
            if mode == .shop {
                g.tab=(tab+1)%3
                precondition(!panel.acceptsTouches(for:g))
                g.tab=tab
            }
            if mode == .pause || mode == .intro {
                g.settingsOpen.toggle()
                precondition(!panel.acceptsTouches(for:g))
                g.settingsOpen.toggle()
            }
            let buttons=panel.items.filter{!$0.action.isEmpty}
            if mode == .spell || mode == .mystery {
                precondition(buttons.contains{$0.action=="tab"} == g.spanish)
                precondition(buttons.contains{$0.action=="ñ"} == g.spanish)
                if g.spanish {
                    let accent=buttons.first{$0.text=="Accent"}!.action
                    g.answer="pu"
                    for expected in ["pú","pü","pu"] {
                        g.typeLetter(accent)
                        precondition(g.answer==expected)
                    }
                }
            }
            if g.settingsOpen {
                for choice in Season.allCases {precondition(buttons.contains{$0.action==choice.action})}
            }
            if mode == .shop {
                let start=tab==1 ? 2:1
                precondition(buttons.filter{Int($0.action) != nil}.map{$0.action}==g.rows.indices.map{String($0+start)})
            }
            for item in buttons {
                precondition(CGRect(x:0,y:0,width:940,height:680).contains(item.frame))
                precondition(!buttons.contains{$0.action != item.action && $0.frame.intersects(item.frame)})
                precondition(panel.hit(CGPoint(x:item.frame.midX,y:item.frame.midY))==item.action)
            }
            if mode == .mystery {precondition(!buttons.contains{$0.action=="right" || $0.action=="1"})}
        }
    }
    g.mode = .shop;g.tab=2;g.bag.powerUps=[.swim,.ammoRig]
    panel.layout(g,review,aim:nil,target:nil)
    precondition(panel.items.filter{$0.text.hasSuffix("Active") && $0.action.isEmpty}.count==2)
    precondition(panel.items.filter{Int($0.action) != nil}.count==PowerUp.allCases.count-2)
    g.mode = .play;g.settingsOpen=false;g.scoped=true;g.fallingBox=0
    panel.layout(g,review,aim:nil,target:nil)
    precondition(panel.radarFrame.maxX<panel.x && panel.items.allSatisfy{!$0.frame.intersects(panel.radarFrame)})
    print("Passed iPad menu layout, left radar and touch target checks")
}
#endif
