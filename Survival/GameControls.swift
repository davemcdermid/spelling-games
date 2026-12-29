// Both front ends send the same actions through the same game modes.
protocol GameControls:AnyObject {
    var g:Game {get}
    var review:Review {get}
    func activate(_ list:WordList)
    func say()
    func stopVoice()
    func nextPrompt()
}

extension GameControls {
    func handle(_ k:String,backwards:Bool=false){
        if g.mode == .map {
            if k=="m" || k=="esc" {g.mode = .play}
            return
        }
        if g.mode == .play && k=="m" {
            g.keys.removeAll()
            g.scoped=false
            g.mode = .map
            return
        }
        if g.mode == .intro || g.mode == .pause {
            if k=="settings" || k=="," {g.settingsOpen.toggle();return}
            if g.settingsOpen {
                switch k {
                case "esc","return":g.settingsOpen=false;return
                case "length":g.showLength.toggle();return
                case "effects":g.effects.toggle();return
                default:break
                }
                if let level=Game.Difficulty(rawValue:k) {g.difficulty=level;return}
                if k != "s" && !k.hasPrefix("season-") {return}
            }
            if let choice=Season.allCases.first(where:{$0.action==k}) {g.seasonChoice=choice;return}
            if k=="s",let i=Season.allCases.firstIndex(of:g.seasonChoice) {
                let count=Season.allCases.count
                g.seasonChoice=Season.allCases[(i+(backwards ? count-1:1))%count]
                return
            }
        }
        if g.mode == .pause && k=="restart" {g.start();return}
        if g.mode == .review {review.handle(k,g);return}
        if k=="p" && [.intro,.dead,.pause,.play].contains(g.mode) {
            review.open(g);return
        }
        if k=="l" && [.intro,.pause,.dead].contains(g.mode) {
            activate(g.progress.list.next);return
        }
        if g.mode == .intro || g.mode == .dead {
            if k=="return"{g.start()}
            return
        }
        if g.mode == .result {
            if k=="return" || k=="esc" {g.mode = .play}
            return
        }
        if k=="esc" {
            if g.mode == .spell {g.streak=0}
            g.activeBox=nil
            stopVoice();g.keys.removeAll()
            g.mode = g.mode == .play ? .pause:.play
            return
        }
        if g.mode == .spell || g.mode == .mystery {
            switch k {
            case " ":say()
            case "right":if g.skipWord() {say()}
            case "return":
                if g.mode == .mystery {
                    stopVoice();g.finishBox()
                } else if !g.answer.isEmpty {stopVoice();g.check();if !g.hint {nextPrompt()}}
            case "delete":if !g.answer.isEmpty {g.answer.removeLast()}
            case "1":if g.mode == .spell {g.hint=true}
            default:g.typeLetter(k)
            }
            return
        }
        if k=="x" && g.mode == .play {
            g.openBox()
            if g.mode == .mystery {say()}
            return
        }
        if k=="t" {g.keys.removeAll();g.mode = .spell;g.nextWord();say();return}
        if k=="b" {g.keys.removeAll();g.mode = g.mode == .shop ? .play:.shop;g.note="";return}
        if g.mode == .shop {
            if k=="left" || k=="right" {g.tab=(g.tab+(k=="left" ? 2:1))%3;g.note=""}
            else if let i=Int(k){g.buy(i-(g.tab==1 ? 2:1))}
        } else if g.mode == .play {
            switch k {
            case " ":g.beginFire()
            case "z":g.useTraversal()
            case "j":g.jump()
            case "g":g.equip(Weapon.grenadeIndex)
            case "tab":g.cycleWeapon(backwards ? -1:1)
            case "f":
                guard g.ladder==nil,g.bag.gun != Weapon.grenadeIndex else{return}
                #if os(macOS)
                g.scoped=true
                #else
                g.scoped.toggle()
                #endif
            case "r":g.levelView()
            default:
                if let number=Int(k) {g.equip(number-2)}
                else {g.keys.insert(k)}
            }
        }
    }
}
