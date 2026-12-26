#if os(macOS)
import Cocoa
#else
import Foundation
#endif

enum WordList:String,CaseIterable {
    case englishY4="English Y4", english="English Y5", spanish="Spanish Y7"
    var next:WordList {
        let lists=Self.allCases
        return lists[(lists.firstIndex(of:self)!+1)%lists.count]
    }
    var words:[Spelling] {
        switch self {
        case .englishY4:return englishY4Words
        case .english:return builtInWords
        case .spanish:return spanishWords
        }
    }
    var progressKey:String {
        switch self {
        case .englishY4:return "spellingProgress.enY4.v1"
        case .english:return "spellingProgress.v1"
        case .spanish:return "spellingProgress.es.v1"
        }
    }
    var letters:String {"abcdefghijklmnopqrstuvwxyz"+(self == .spanish ? "áéíóúñü":"")}
    static let preference="selectedWordList"
    static func selected(_ defaults:UserDefaults)->WordList {
        WordList(rawValue:defaults.string(forKey:preference) ?? "") ?? .english
    }
#if os(macOS)
    func speaker()->NSSpeechSynthesizer? {
        let locale=self == .spanish ? "es_ES":"en_GB"
        let matches=NSSpeechSynthesizer.availableVoices.filter {
            let code=NSSpeechSynthesizer.attributes(forVoice:$0)[.localeIdentifier] as? String
            return code?.prefix(2)==locale.prefix(2)
        }
        let local=matches.filter {NSSpeechSynthesizer.attributes(forVoice:$0)[.localeIdentifier] as? String == locale}
        let voice=local.first{$0.rawValue.contains(".compact.")} ?? local.first ?? matches.first
        if let voice=voice {return NSSpeechSynthesizer(voice:voice)}
        return self == .spanish ? nil:NSSpeechSynthesizer()
    }
#endif
}
// One history per list for this run, independent of saved progress.
struct WordSession {
    private var recent=[String]()
    var missed=Set<String>()

    mutating func draw(from words:[Spelling],preferMissed:Bool=Bool.random())->Spelling {
        // Short custom lists use the longest possible gap.
        let gap=min(10,words.count-1)
        let eligible=words.filter{!recent.contains($0.text)}
        let review=preferMissed ? eligible.filter{missed.contains($0.text)}:[]
        let chosen=review.randomElement() ?? eligible.randomElement()!
        recent.append(chosen.text)
        if recent.count>gap {recent.removeFirst()}
        return chosen
    }
}

extension Game {
    var spanish:Bool {progress.list == .spanish}
    var canChangeList:Bool {[.intro,.play,.pause,.dead,.shop].contains(mode)}
    func selectList(_ list:WordList,defaults:UserDefaults){
        guard canChangeList else{return}
        progress=ProgressLog(list:list,defaults:defaults)
        defaults.set(list.rawValue,forKey:WordList.preference)
        word=list.words[0];answer="";hint=false;retry=false;note=""
        keys.removeAll()
    }
    func typeLetter(_ key:String){
        if key=="tab" && spanish,let last=answer.last {
            let accents:[Character:Character]=["a":"á","e":"é","i":"í","o":"ó","u":"ú","n":"ñ",
                "á":"a","é":"e","í":"i","ó":"o","ú":"ü","ü":"u","ñ":"n"]
            if let replacement=accents[last] {answer.removeLast();answer.append(replacement)}
        } else if key.count==1 && progress.list.letters.contains(key) && answer.count<16 {
            answer+=key
        }
    }
}

#if os(macOS)
extension HUD:NSMenuItemValidation {
    func installWordMenu(_ menu:NSMenu){
        let root=NSMenuItem(title:"Word List",action:nil,keyEquivalent:"")
        let choices=NSMenu(title:"Word List")
        menu.addItem(root);root.submenu=choices
        for list in WordList.allCases {
            let item=choices.addItem(withTitle:list.rawValue,action:#selector(chooseList(_:)),keyEquivalent:"")
            item.target=self
        }
    }
    func validateMenuItem(_ menuItem:NSMenuItem)->Bool {
        if menuItem.action == #selector(chooseList(_:)) {
            menuItem.state=menuItem.title==g.progress.list.rawValue ? .on:.off
            return g.canChangeList
        }
        return true
    }
    @objc func chooseList(_ sender:NSMenuItem){
        if let list=WordList(rawValue:sender.title) {activate(list)}
    }
    func activate(_ list:WordList){
        guard g.canChangeList else{return}
        promptID+=1
        voice?.stopSpeaking()
        g.selectList(list,defaults:.standard)
        voice=list.speaker()
        voice?.rate=g.spanish ? 128:145
    }
}

func testWordLists(_ store:UserDefaults){
    let g=Game();g.testing=true
    var short=WordSession()
    let words=Array(builtInWords.prefix(5))
    let cycle=(0..<5).map{_ in short.draw(from:words).text}
    precondition(Set(cycle).count==5 && short.draw(from:words).text==cycle[0])
    g.mode = .mystery;g.nextWord();g.answer="!";g.finishBox()
    precondition(g.wordSessions[.english]?.missed.contains(g.word.text)==true)
    g.start()
    precondition(g.wordSessions.isEmpty)
    for list in WordList.allCases {
        var session=WordSession()
        let first=session.draw(from:list.words)
        session.missed.insert(first.text)
        var seen=[first.text]
        for _ in 0..<min(10,list.words.count-1) {
            let next=session.draw(from:list.words,preferMissed:true)
            precondition(!seen.contains(next.text))
            seen.append(next.text)
        }
        precondition(session.draw(from:list.words,preferMissed:true).text==first.text)
        let practice=Game()
        practice.testing=true
        practice.progress=ProgressLog(list:list)
        practice.mode = .spell;practice.nextWord()
        let previous=practice.word.text
        practice.answer="x";practice.check()
        precondition(practice.word.text==previous && practice.wordSessions[list]?.missed.contains(previous)==true)
        practice.answer="abc"
        let before=practice.progress.csv
        precondition(practice.skipWord() && practice.word.text != previous)
        precondition(list.words.contains{$0.text==practice.word.text})
        precondition(!practice.hint && !practice.retry && practice.answer.isEmpty && practice.note.isEmpty)
        precondition(practice.progress.csv==before && practice.bag.coins==0)
        practice.mode = .mystery
        let challenge=practice.word.text
        precondition(!practice.skipWord() && practice.word.text==challenge)
        practice.mode = .spell
        var earned=0
        func correct(){
            earned+=practice.reward
            practice.answer=practice.word.text;practice.check()
        }
        for _ in 1..<Tuning.Spelling.streakLength {correct()}
        precondition(practice.streak==Tuning.Spelling.streakLength-1 && practice.skipWord() && practice.streak==0)
        correct()
        practice.answer="!";practice.check()
        precondition(practice.streak==0 && practice.bag.coins==earned)
        for _ in 0..<2 {
            for _ in 1..<Tuning.Spelling.streakLength {correct()}
            precondition(practice.streak==Tuning.Spelling.streakLength-1 && practice.bag.coins==earned)
            correct();earned+=Tuning.Spelling.bonus
            precondition(practice.streak==0 && practice.bag.coins==earned && practice.note.contains("+"+String(Tuning.Spelling.bonus)))
        }
    }
    let old=ProgressLog(defaults:store).csv
    precondition(WordList.english.next.next == .englishY4 && WordList.englishY4.next == .english)
    g.selectList(.englishY4,defaults:store)
    precondition(WordList.selected(store) == .englishY4 && !g.spanish && g.progress.records.isEmpty)
    precondition(englishY4Words.count==108 && Set(englishY4Words.map{$0.text}).count==108)
    g.progress.submit("accident",correct:true,hinted:false,defaults:store)
    g.start();g.remainingBoxes=[0];g.pos=g.world.crates[0];g.openBox()
    precondition(g.mode == .mystery && englishY4Words.contains{$0.text==g.word.text})
    g.mode = .pause
    precondition(ProgressLog(list:.englishY4,defaults:store)["accident"].independent==1)
    print("Passed English Y4 progress and mystery box checks")
    g.selectList(.spanish,defaults:store)
    precondition(WordList.selected(store) == .spanish && g.progress.records.isEmpty)
    precondition(spanishWords.count>=100 && Set(spanishWords.map{$0.text}).count==spanishWords.count)
    for word in spanishWords {
        precondition(!word.meaning.isEmpty && word.text.count<=14 && word.text.allSatisfy{WordList.spanish.letters.contains($0)})
        let tokens=word.phrase.lowercased().split(whereSeparator:{!$0.isLetter})
        precondition(tokens.contains(Substring(word.text)),word.text)
    }
    g.start();g.mode = .spell;g.nextWord()
    precondition(!g.word.meaning.isEmpty)
    g.selectList(.english,defaults:store);precondition(g.spanish)
    g.word=spanishWords.first{$0.text=="años"}!
    for key in ["a","n","tab","o","s"] {g.typeLetter(key)}
    precondition(g.answer=="años");g.check()
    precondition(g.progress["años"].independent==1 && g.progress.csv.contains("años,medium,1,0,1,0,"))
    g.mode = .play;g.remainingBoxes=[0];g.pos=g.world.crates[0];g.openBox()
    precondition(g.mode == .mystery && !g.word.meaning.isEmpty)
    g.progress.submit("lápiz",correct:true,hinted:true,defaults:store)
    g.mode = .pause;g.selectList(.english,defaults:store)
    precondition(g.progress.csv==old && g.word.meaning.isEmpty)
    g.selectList(.spanish,defaults:store)
    precondition(g.progress["lápiz"].assisted==1)
    print("Passed word list and accent checks with",spanishWords.count,"Spanish words")
}

#endif
