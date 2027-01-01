import QtQuick
import QtTest
import Quickshell
import qs.Commons
import "../src"
import "izvor.js" as Izvor

// news.py says everything again with every message: the lists of the island change only when their content does. The real Service
// under the real Overview, so that what comes while the overview is open is shown.
Item {
  id: root
  width: 1000
  height: 1100

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function shown(item, name) { return find(item, name).filter(function(x) { return x.visible }) }

  function pull(n, text) {
    return { key: "pr:" + n, kind: "prfail", repo: "horvind-admin", text: text || "Popravak " + n, url: "https://github.com/o/r/pull/" + n, since: 1000 * n }
  }
  function limit(pct) {
    return { provider: "claude", accountId: "max", account: "max", accountFull: "Claude max", plan: "Max 5x", active: true, paused: false, group: "Claude",
      short: "5h", rowLabel: "5 h", name: "Claude 5h", pct: pct, stale: false, resetsAt: 2000000000, resets: "", fetched: 1, main: true }
  }
  function main(done) { return { key: "main:a/b", number: 7, repo: "a/b", title: "Spajanje", url: "https://github.com/a/b/pull/7", done: done, total: 4, since: 5000 } }
  // A fresh copy every time, as a line read from news.py is.
  function news(prs, pct, done) { return JSON.parse(JSON.stringify({ open: prs, prs: prs, limits: [limit(pct === undefined ? 20 : pct)], main: [main(done === undefined ? 1 : done)] })) }

  Component { id: overviewComp; Overview { width: 940; rows: []; fresh: ({}); more: 0; live: true } }
  Component { id: spyComp; SignalSpy {} }

  TestCase {
    name: "NovostiIste"
    when: windowShown

    property var s: null

    function init() {
      mouseMove(root, root.width - 2, root.height - 2)
      s = Qt.createQmlObject(Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text, root, Qt.resolvedUrl("../src/Service.qml"))
      s.demo = true
    }
    function cleanup() { s.destroy(); wait(1) }

    function spies() {
      return ["prs", "openPrs", "limits", "mains"].map(function(name) { return spyComp.createObject(root, { target: s, signalName: name + "Changed" }) })
    }
    function counts(list) { return list.map(function(x) { return x.count }) }

    function test_01_the_same_news_twice_changes_no_list() {
      s.takeNews(news([pull(1), pull(2)]))
      var spy = spies()
      s.takeNews(news([pull(1), pull(2)]))
      compare(counts(spy), [0, 0, 0, 0], "prs, openPrs, limits, mains")
      spy.forEach(function(x) { x.destroy() })
    }

    function test_02_a_changed_item_comes() {
      s.takeNews(news([pull(1), pull(2)]))
      var spy = spies()
      s.takeNews(news([pull(1), pull(2, "Drugi naslov")]))
      compare(counts(spy), [1, 1, 0, 0])
      compare(s.openPrs[1].text, "Drugi naslov")
      s.takeNews(news([pull(1), pull(2, "Drugi naslov")], 55))
      compare(counts(spy), [1, 1, 1, 0])
      compare(s.limits[0].pct, 55)
      s.takeNews(news([pull(1), pull(2, "Drugi naslov")], 55, 3))
      compare(counts(spy), [1, 1, 1, 1])
      compare(s.mains[0].done, 3)
      spy.forEach(function(x) { x.destroy() })
    }

    function test_03_none_one_more_and_back_while_the_overview_is_open() {
      s.takeNews(news([]))
      var v = overviewComp.createObject(root, { otok: s })
      wait(300)
      function cards() { return root.shown(v, "prCard").length + root.shown(v, "prBig").length }
      var steps = [0, 1, 1, 3, 3, 1, 0, 0, 2]
      steps.forEach(function(n, i) {
        var prs = []
        for (var k = 1; k <= n; k++) prs.push(pull(k))
        s.takeNews(news(prs))
        tryVerify(function() { return cards() === n }, 2000, "step " + i + ": " + n + " shown")
        compare(s.prs.length, n)
      })
      v.destroy()
    }
  }
}
