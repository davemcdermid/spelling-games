#if os(macOS)
import Cocoa
#else
import Foundation
#endif

struct WordRecord:Codable {
    var independent=0, assisted=0, mistakes=0
    var lastAttempt:Date?
    var total:Int {independent+assisted}
}

struct ProgressLog {
    private(set) var records=[String:WordRecord]()
    let list:WordList
    init(list:WordList = .defaultList,defaults:UserDefaults?=nil){
        self.list=list
        if let data=defaults?.data(forKey:list.progressKey),
           let saved=try? JSONDecoder().decode([String:WordRecord].self,from:data){records=saved}
    }
    subscript(_ word:String)->WordRecord {records[word] ?? WordRecord()}
    mutating func submit(_ word:String, correct:Bool, hinted:Bool, defaults:UserDefaults?){
        var record=self[word]
        record.lastAttempt=Date()
        if !correct {record.mistakes+=1}
        else if hinted {record.assisted+=1}
        else {record.independent+=1}
        records[word]=record
        if let store=defaults {store.set(try! JSONEncoder().encode(records),forKey:list.progressKey)}
    }
    var csv:String {
        let grades=Dictionary(uniqueKeysWithValues:list.words.map{($0.text,String(describing:$0.grade))})
        let date=ISO8601DateFormatter()
        var output="word,grade,without_hint,with_hint,total_completed,incorrect_submissions,last_attempt_utc\r\n"
        for word in Set(grades.keys).union(records.keys).sorted(){
            let r=self[word]
            let stamp=r.lastAttempt.map{date.string(from:$0)} ?? ""
            output+="\(word),\(grades[word] ?? "archived"),\(r.independent),\(r.assisted),\(r.total),\(r.mistakes),\(stamp)\r\n"
        }
        return output
    }
}
extension Game {
    func recordAnswer(){
        attempts+=1
        if answer==word.text {correctAnswers+=1}
        if answer != word.text {wordSessions[progress.list,default:WordSession()].missed.insert(word.text)}
        playSound?(answer==word.text ? .success:.incorrect)
        progress.submit(word.text,correct:answer==word.text,hinted:hint,defaults:testing ? nil:.standard)
    }
}

final class Review {
    let filters=["Attempted","With hints","Without hints","Mistakes","All words"]
    var previous=Mode.intro, filter=0, page=0, search="", status=""
    var words=[String]()
    var totals=WordRecord(), completed=0, available=0
    let perPage=9
    var pages:Int {max(1,(words.count+perPage-1)/perPage)}
    func open(_ g:Game){
        previous=g.mode;g.mode = .review;g.keys.removeAll()
        search="";status="";filter=g.progress.records.isEmpty ? 4:0
        refresh(g.progress)
    }
    func refresh(_ log:ProgressLog){
        page=0
        let list=Set(log.list.words.map{$0.text}).union(log.records.keys)
        available=list.count
        completed=0;totals=WordRecord()
        let query=search.folding(options:.diacriticInsensitive,locale:nil)
        words=list.filter {word in
            let r=log[word]
            if r.total>0 {completed+=1}
            totals.independent+=r.independent
            totals.assisted+=r.assisted
            totals.mistakes+=r.mistakes
            guard search.isEmpty || word.folding(options:.diacriticInsensitive,locale:nil).contains(query) else{return false}
            switch filter {
            case 0:return r.lastAttempt != nil
            case 1:return r.assisted>0
            case 2:return r.independent>0
            case 3:return r.mistakes>0
            default:return true
            }
        }.sorted()
    }
    func handle(_ k:String,_ g:Game){
        status=""
        switch k {
        case "esc":g.mode=previous
        case "left":page=max(0,page-1)
        case "right":page=min(pages-1,page+1)
        case "up","down":
            filter=(filter+filters.count+(k=="up" ? -1:1))%filters.count
            refresh(g.progress)
        case "delete":
            if !search.isEmpty {search.removeLast();refresh(g.progress)}
        case "return":
#if os(macOS)
            let panel=NSSavePanel()
            panel.nameFieldStringValue="Spell to Survive \(g.progress.list.rawValue) Progress.csv"
            panel.allowedFileTypes=["csv"]
            if panel.runModal() == .OK,let url=panel.url {
                do {
                    try g.progress.csv.write(to:url,atomically:true,encoding:.utf8)
                    status="Saved all words to CSV"
                } catch {status="Could not save. Try another folder."}
            }

#endif
            break
        default:
            if k.count==1 && g.progress.list.letters.contains(k) && search.count<14 {
                search+=k;refresh(g.progress)
            }
        }
    }
}

#if os(macOS)
extension HUD {
    func drawReview(){
        let x=bounds.midX,top=bounds.midY-253
        func panel(_ offset:CGFloat,_ width:CGFloat,_ height:CGFloat,_ color:Int){
            ink(color).setFill()
            NSBezierPath(roundedRect:NSRect(x:x-width/2,y:top+offset,width:width,height:height),xRadius:10,yRadius:10).fill()
        }
        func text(_ value:String,_ dx:CGFloat,_ dy:CGFloat,_ size:CGFloat=15,_ color:Int=white){
            let string=value as NSString
            let attr:[NSAttributedString.Key:Any]=[.font:NSFont.systemFont(ofSize:size,weight:.bold),.foregroundColor:ink(color)]
            string.draw(at:NSPoint(x:x+dx-string.size(withAttributes:attr).width/2,y:top+dy),withAttributes:attr)
        }
        ink(navy).withAlphaComponent(0.58).setFill();bounds.fill()
        panel(0,750,506,navy)
        text("SPELLING PROGRESS   •   "+g.progress.list.rawValue,0,13,25,gold)
        let r=review
        text("\(r.completed) of \(r.available) words completed",0,49,16)
        text("\(r.totals.independent) without hints",-219,75,16,mint)
        text("\(r.totals.assisted) with hints",0,75,16,gold)
        text("\(r.totals.mistakes) incorrect",219,75,16,0xff9b95)
        panel(104,702,33,0x203c56)
        text("↑ ↓   "+r.filters[r.filter],-222,111,15,mint)
        text(r.search.isEmpty ? "Type to find a word":"Find   "+r.search,0,111)
        text("←   \(r.page+1) / \(r.pages)   →",249,111,15,mint)
        let cols:[CGFloat]=[-240,-74,48,151,270]
        for (i,title) in ["Word","Without hint","With hint","Total","Incorrect"].enumerated(){
            text(title,cols[i],148,14)
        }
        for (i,word) in r.words.dropFirst(r.page*r.perPage).prefix(r.perPage).enumerated(){
            let y=172+CGFloat(i)*26
            if i%2==0 {panel(y,702,25,0x192f47)}
            let record=g.progress[word]
            text(word,cols[0],y+3)
            for (j,n) in [record.independent,record.assisted,record.total,record.mistakes].enumerated(){
                text(String(n),cols[j+1],y+3,15,n==0 ? 0x92a6be:[mint,gold,white,0xff9b95][j])
            }
        }
        if r.words.isEmpty {text("No matching words in this filter.",0,265,17)}
        text(r.status.isEmpty ? "Seeing the written word counts as a hint. Audio replay is free.":r.status,0,415,14,mint)
        text("↑ ↓ Filter     ← → Page     RETURN Export all to CSV     ESC Back",0,460,16)
    }
}

#endif
