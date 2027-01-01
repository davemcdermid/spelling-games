import Foundation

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
        if let team=g.coop,team.reconnecting {
            if k=="esc" || k=="endRun" {team.leave()}
            return
        }
        if g.mode == .play && g.launchCount>0 && k != "esc" {
            if ["w","a","s","d","up","left","down","right","q","e","i","k"].contains(k) {g.keys.insert(k)}
            return
        }
        if g.mode == .boxWait {return}
        if g.mode == .pause && !g.settingsOpen {
            if g.helpOpen {
                if ["esc","return","back"].contains(k) {g.helpOpen=false}
                return
            }
            if k=="help" {g.helpOpen=true;return}
            if k=="endRun" {
                if let team=g.coop {
                    if team.host {team.send(.wipe)}
                    team.leave()
                } else {
                    stopVoice();g.keys.removeAll();g.stick = .zero;g.mode = .intro;g.lanNote=""
                }
                return
            }
        }
        if g.mode == .intro && !g.settingsOpen {
            if g.teamSummary {
                if ["esc","return","back"].contains(k) {g.teamSummary=false;g.lanNote=""}
                return
            }
            if let team=g.coop {
                if k=="esc" {team.leave()}
                if k=="return" {team.launch()}
                return
            }
            if g.bestTimesOpen {
                if ["esc","return","back"].contains(k) {g.bestTimesOpen=false}
                return
            }
            if k=="practice" || k=="t" {
                g.practicing=true;g.attempts=0;g.correctAnswers=0
                g.wordSessions.removeAll();g.mode = .spell;g.nextWord();say()
                return
            }
            if k=="bestTimes" {g.bestTimesOpen=true;return}
            if k=="h" || k=="j" {
                g.lanNote=""
                let team=Coop(self,host:k=="h")
                g.coop=team;team.connect();return
            }
        }
        if let team=g.coop,team.running {
            if g.mode == .pause {
                if k=="esc" {team.request(.pause(false))}
                return
            }
            if team.shopping {
                if ["return","esc","b"].contains(k) {team.finishShopping();return}
                if k=="t" || g.downed {return}
            }
            if g.mode == .spell {
                if team.countdown>0 || team.waiting || k=="esc" {return}
                if k=="right" {
                    stopVoice();g.streak=0;team.advance()
                    if team.completed<5 {g.nextWord();say()}
                    return
                }
                if k=="return" {
                    guard !g.answer.isEmpty else{return}
                    stopVoice()
                    let correct=g.answer==g.word.text
                    g.check()
                    if correct {
                        team.advance()
                        if team.completed<5 {nextPrompt()}
                    }
                    return
                }
            }
            if g.mode == .play && k=="esc" {team.request(.pause(true));return}
            if (g.mode == .play || g.mode == .shop) && k=="t" {team.request(.spell);return}
            if g.mode == .play && g.downed {return}
            if g.mode == .play && k=="x" {
                if g.nearbyBox != nil && !g.lockedGuns.isEmpty {team.request(.boxRequest(UUID()))}
                return
            }
            if g.mode == .play && k=="v" {team.revive();return}
            if k=="b" && team.buyingRevive {return}
        }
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
        if g.mode == .pause && k=="restart" {g.startRun();return}
        if g.mode == .review {review.handle(k,g);return}
        if k=="p" && [.intro,.dead,.pause,.play].contains(g.mode) {
            review.open(g);return
        }
        if k=="l" && [.intro,.pause,.dead].contains(g.mode) {
            activate(g.progress.list.next);return
        }
        if g.mode == .intro || g.mode == .dead {
            if g.mode == .dead && g.offerAssist && (k=="a" || k=="assist") {g.startRun(assist:true);return}
            if k=="return"{g.startRun()}
            return
        }
        if g.mode == .result {
            if k=="return" || k=="esc" {g.mode = .play}
            return
        }
        if k=="esc" {
            if g.mode == .mystery,let team=g.coop {
                stopVoice();g.activeBox=nil;g.mode = .boxWait;team.finishBoxTurn();return
            }
            if g.practicing {
                stopVoice();g.practicing=false;g.mode = .intro;g.answer="";g.note=""
                return
            }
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
        guard g.mode == .play || g.mode == .shop else{return}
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
                guard g.ladder==nil,g.bag.canScope else{return}
                #if os(macOS)
                g.scoped=true
                #else
                g.scoped.toggle()
                #endif
            case "r":g.levelView()
            default:
                if let number=Int(k),(1...9).contains(number) {g.equip(number==1 ? Weapon.batIndex:number-2)}
                else {g.keys.insert(k)}
            }
        }
    }
}
