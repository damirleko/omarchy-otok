import QtQuick
import QtTest
import Quickshell
import "../src"
import "izvor.js" as Izvor

// 1.122.0: s kartice gotovog posla iz T3 Codea odgovara se kao Orci. Pravi Service i IslandRow; reply.sh se ne pokreće (mock Process).
Item {
  id: root
  width: 1920
  height: 1080

  readonly property string env: "22222222-3333-4444-5555-666666666666"
  readonly property string tid: "0b6f3c1e-2222-4444-8888-123456789abc"

  function service() {
    var x = new XMLHttpRequest()
    x.open("GET", Qt.resolvedUrl("../src/Service.qml"), false)
    x.send()
    var src = Izvor.strict(x.responseText, "Service.qml").replace("Island { otok: root }", "Item {}")
      .replace("property int inboxCalls: 0", "property int inboxCalls: 0; property var last: null")
      .replace('p.command = ["bash", script("reply.sh"), job.to, msg]', 'p.command = ["bash", script("reply.sh"), job.to, msg]; root.last = p').text
    var s = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
    s.demo = true
    return s
  }
  function job(over) {
    return Object.assign({ key: "cc:s1", kind: "done", app: "t3", name: "Claude", avatar: "", text: "h-102", where: "h-102", ask: "", to: "", options: [],
      notes: [], best: -1, said: "Gotovo.", since: Date.now(), ms: 1000, pids: [], chat: env + "/" + tid }, over || {})
  }
  function field(item) {
    if (item.maximumLength === 2000) return item
    var kids = item.children || []
    for (var i = 0; i < kids.length; i++) { var f = field(kids[i]); if (f) return f }
    return null
  }
  Component { id: rowComp; IslandRow { width: 400; live: true } }

  TestCase {
    name: "OdgovorT3"
    when: windowShown

    function test_1_which_jobs_can_be_talked_to() {
      var s = service()
      verify(s.canTalk(job()))
      verify(s.canTalk(job({ chat: env + "/mcp:" + tid })))
      var bad = ["", tid, env + "/", "/" + tid, "local_" + tid, env + "/" + tid + "/x", env + "/x:" + tid, "mcp:" + env + "/" + tid, env + "/mcp:mcp:" + tid]
      for (var i = 0; i < bad.length; i++) verify(!s.canTalk(job({ chat: bad[i] })), bad[i])
      verify(!s.canTalk(job({ app: "amp", chat: "T-" + tid })))
      verify(!s.canTalk(job({ app: "claude", chat: env + "/" + tid })))
      compare(s.talk(job()).to, "t3:" + tid)
      compare(s.talk(job({ chat: env + "/mcp:" + tid })).to, "t3:mcp:" + tid)
      compare(s.talk(job()).key, "done:cc:s1")
      var orca = job({ app: "orca", key: "bot:x", chat: tid })
      verify(s.canTalk(orca))
      compare(s.talk(orca).to, tid)
      s.destroy()
    }

    function test_2_the_card_sends_to_the_thread_and_keeps_the_words_when_it_fails() {
      var s = service()
      s.rawWait = [job()]
      s.applyWait()
      var j = s.wait[0]
      var row = rowComp.createObject(root, { otok: s, kind: j.kind, jobs: [j], big: true })
      verify(row.talks && row.answerable, "red s kojim se razgovara")
      s.startReply(row.to)
      tryVerify(function() { return row.typing })
      var input = field(row)
      verify(input !== null)
      input.text = "Nastavi čćšž"
      s.demo = false
      s.answer(row.to, input.text)
      var p = s.last
      verify(p !== null)
      compare(p.command.length, 4)
      verify(String(p.command[1]).indexOf("reply.sh") > 0)
      compare(p.command[2], "t3:" + root.tid)
      compare(p.command[3], "Nastavi čćšž")
      p.stdout.read("error: T3 Code nije upaljen")
      p.exited(0, 0)
      compare(s.replies[row.to.key], "T3 Code nije upaljen")
      verify(row.typing, "polje ostaje")
      compare(input.text, "Nastavi čćšž")
      s.demo = true
      row.destroy(); s.destroy()
    }
  }
}
