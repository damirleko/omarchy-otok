import QtQuick
import QtTest
import qs.Commons
import qs.Commons as Commons
import ".."

Item {
  id: root
  width: 960
  height: 700

  function findByName(item, name) {
    if (!item) return null
    if (item.objectName === name) return item
    var kids = item.children || []
    for (var i = 0; i < kids.length; i++) {
      var found = findByName(kids[i], name)
      if (found) return found
    }
    return null
  }

  function findAllByName(item, name, out) {
    out = out || []
    if (!item) return out
    if (item.objectName === name) out.push(item)
    var kids = item.children || []
    for (var i = 0; i < kids.length; i++) findAllByName(kids[i], name, out)
    return out
  }

  Component {
    id: mockOtokComp
    QtObject {
      id: otok
      property double now: 1765642800000
      property var ampOrbs: []
      property var ampRunner: []
      property int orbsMost: 2
      property var openPrs: []
      property var limits: []
      property var doneToday: []
      property var bots: []
      property var wait: []
      property var music: null
      property var clock: null
      property var film: ({ some: false, rec: 0, recTime: "", reminders: [] })
      property var replies: ({})
      property string typingKey: ""
      property string newKey: "new"
      property string toBot: ""
      property bool sentNew: false
      property string draft: ""
      property bool timed: false
      property double quietUntil: 0
      property int longMs: 30 * 60000
      property color waitColor: "#FF5A1F"
      property color filledInk: "#0F1215"
      property string ampIcon: ""
      property string claudeIcon: ""
      property string orcaIcon: ""

      function dim(p) { return Util.alpha(Commons.Color.popups.text, p) }
      function ink(c) { return c }
      function percent(n) { return n + "\u202F%" }
      function limitLabel(l) { return l.group.replace("Claude Google", "Google").replace("Claude Fable", "Fable") + (l.short === "5h" ? " 5 h" : " tj.") }
      function limitLeft(l) { return Math.max(0, 100 - l.pct) }
      function limitTint(left) { return left <= 5 ? Commons.Color.urgent : left <= 20 ? Commons.Color.warning : Commons.Color.accent }
      function windowLeft(l) { return 50 }
      function renewsIn(l) { return l.resets || "2 h" }
      function duration(ms) { return Math.max(1, Math.round(ms / 60000)) + " min" }
      function brief(t, m) { return String(t || "").slice(0, m) }
      function appIcon(j) { return "" }
      function openJob(j) {}
      function openPr(j) {}
      function seenPr(j) {}
      function quick(w) {}
      function toggleQuiet() {}
      function settleAll() {}
    }
  }

  Component {
    id: overviewComp
    Overview {
      width: 780
      rows: []
      fresh: ({})
      more: 0
      live: false
    }
  }

  TestCase {
    id: tc
    name: "PoliranjeOtoka"
    when: windowShown

    function makeLimits() {
      return [
        { group: "Claude", short: "5h", pct: 7, stale: false, resets: "3 h" },
        { group: "Claude", short: "7d", pct: 96, stale: false, resets: "2 d" },
        { group: "Claude Fable", short: "7d", pct: 56, stale: false, resets: "4 d" },
        { group: "Gemini", short: "5h", pct: 1, stale: false, resets: "4 h" },
        { group: "Gemini", short: "7d", pct: 0, stale: false, resets: "6 d" }
      ]
    }

    function makePrs() {
      return [
        { url: "https://github.com/org/repo/pull/42", text: "Poliranje pregleda", kind: "prdone", draft: false }
      ]
    }

    function makeWorkRows(n) {
      var list = []
      for (var i = 0; i < n; i++) {
        list.push({ id: "w" + i, kind: "work", jobs: [{ key: "w" + i, name: "Agent " + i, text: "Posao " + i, since: 1765642700000 }] })
      }
      return list
    }

    function loadRealService() {
      var xhr = new XMLHttpRequest()
      try {
        xhr.open("GET", Qt.resolvedUrl("../Service.qml"), false)
        xhr.send()
      } catch (e) {
        fail("Ne mogu učitati ../Service.qml (pokreni s QML_XHR_ALLOW_FILE_READ=1): " + e)
      }
      verify((xhr.status === 200 || xhr.status === 0) && xhr.responseText && xhr.responseText.length > 0,
        "Neuspješno čitanje ../Service.qml (status=" + xhr.status + "; treba QML_XHR_ALLOW_FILE_READ=1)")
      verify(xhr.responseText.indexOf("function pump()") >= 0, "../Service.qml ne sadrži pump()")
      verify(xhr.responseText.indexOf("Island { otok: root }") >= 0, "../Service.qml ne sadrži očekivani Island { otok: root }")
      var src = xhr.responseText.replace("Island { otok: root }", "Item {}")
      var svc = Qt.createQmlObject(src, root, Qt.resolvedUrl("../Service.qml"))
      verify(svc !== null, "Instanciranje ../Service.qml nije uspjelo")
      return svc
    }

    function test_1_amp_hides_when_idle_and_first_rules() {
      var otok = mockOtokComp.createObject(root, {
        limits: makeLimits(),
        doneToday: [{ at: 1765640000000, name: "Doktor", text: "Zadatak", ms: 120000 }]
      })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)

      // Idle Amp + limits only -> ampPart hidden, roomy true, doneToday on left, limitsPart is first (no top rule)
      verify(!view.hasAmp)
      verify(view.hasRight)
      verify(view.roomy)
      var ampPart = findByName(view, "ampPart")
      var prsPart = findByName(view, "prsPart")
      var limitsPart = findByName(view, "limitsPart")
      var peopleDone = findByName(view, "peopleDone")
      var factsDone = findByName(view, "factsDone")
      verify(ampPart && !ampPart.visible)
      verify(prsPart && !prsPart.visible)
      verify(limitsPart && limitsPart.visible)
      verify(limitsPart.first)
      verify(!findByName(limitsPart, "partRule").visible)
      verify(peopleDone.active && peopleDone.item !== null)
      verify(!peopleDone.item.first)
      verify(!factsDone.active)

      // Add open PR -> prsPart becomes first (no rule), limitsPart gets rule
      otok.openPrs = makePrs()
      wait(10)
      verify(prsPart.visible)
      verify(prsPart.first)
      verify(!findByName(prsPart, "partRule").visible)
      verify(!limitsPart.first)
      verify(findByName(limitsPart, "partRule").visible)

      // 3 active workers -> roomy becomes false, doneToday moves to facts with first=true, prsPart gets rule
      view.rows = makeWorkRows(3)
      wait(10)
      verify(!view.roomy)
      verify(!peopleDone.active)
      verify(factsDone.active && factsDone.item !== null)
      verify(factsDone.item.first)
      verify(!findByName(factsDone.item, "partRule").visible)
      verify(!prsPart.first)
      verify(findByName(prsPart, "partRule").visible)

      // Activate an Amp orb -> ampPart appears with first=true, factsDone gets rule
      otok.ampOrbs = [{ key: "amp:1", app: "amp", exec: "orb", name: "Amp", topic: "Test nit", text: "Radi" }]
      wait(10)
      verify(view.hasAmp)
      verify(ampPart.visible)
      verify(ampPart.first)
      verify(!findByName(ampPart, "partRule").visible)
      verify(!factsDone.item.first)
      verify(findByName(factsDone.item, "partRule").visible)

      // No Amp, no PRs, no limits -> hasRight=false -> roomy=false so doneToday stays in facts with first=true
      view.rows = []
      otok.ampOrbs = []
      otok.openPrs = []
      otok.limits = []
      wait(10)
      verify(!view.hasAmp)
      verify(!view.hasRight)
      verify(!view.roomy)
      verify(factsDone.active && factsDone.item !== null)
      verify(factsDone.item.first)
      verify(!findByName(factsDone.item, "partRule").visible)

      view.destroy()
      wait(0)
      otok.destroy()
    }

    function test_2_limits_collapse_and_expand_and_no_claude_case() {
      var limits = makeLimits().concat([
        { group: "Claude Google", short: "5h", pct: 85, stale: false, resets: "1 h" }
      ])
      var otok = mockOtokComp.createObject(root, { limits: limits })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)

      compare(view.mainLimits.length, 3)
      compare(view.otherLimits.length, 3)
      compare(view.otherLimitNames, "Gemini · Google")
      compare(view.otherMinRest, 15)
      verify(!view.moreLimits)

      var moreRow = findByName(view, "moreLimitsRow")
      var otherCol = findByName(view, "otherLimitsCol")
      verify(moreRow && moreRow.visible)
      verify(otherCol && !otherCol.visible)

      var widthBefore = view.factsWidth
      var heightCollapsed = view.implicitHeight

      // Click toggle row -> expands otherLimits without changing factsWidth
      mouseClick(moreRow, moreRow.width / 2, moreRow.height / 2)
      wait(20)
      verify(view.moreLimits)
      verify(otherCol.visible)
      compare(view.factsWidth, widthBefore)
      verify(view.implicitHeight > heightCollapsed)

      // Click again -> collapses back
      mouseClick(moreRow, moreRow.width / 2, moreRow.height / 2)
      wait(20)
      verify(!view.moreLimits)
      verify(!otherCol.visible)
      compare(view.implicitHeight, heightCollapsed)

      // All other limits stale -> otherMinRest is -1 (shows count instead of %)
      otok.limits = [
        { group: "Claude", short: "5h", pct: 10, stale: false },
        { group: "Gemini", short: "5h", pct: 20, stale: true },
        { group: "Claude Google", short: "7d", pct: 30, stale: true }
      ]
      wait(10)
      compare(view.otherMinRest, -1)

      // No Claude limits -> otherLimits shown directly, no collapsed row
      otok.limits = [
        { group: "Gemini", short: "5h", pct: 1, stale: false },
        { group: "Claude Google", short: "7d", pct: 5, stale: false }
      ]
      wait(10)
      compare(view.mainLimits.length, 0)
      compare(view.otherLimits.length, 2)
      verify(!moreRow.visible)
      verify(!otherCol.visible)

      view.destroy()
      wait(0)
      otok.destroy()
    }

    function test_3_service_drop_queue_plays_both_agents_in_order() {
      var prevScale = Style.durationScale
      var prevReduce = Style.reduceMotion
      Style.reduceMotion = false
      Style.durationScale = 0.02

      var svc = loadRealService()
      svc.demo = true
      svc.addMini({
        withClock: true,
        screenName: "DP-1",
        calendarOpen: false,
        spout: function() { return Qt.point(100, 26) },
        box: function() { return Qt.rect(80, 0, 100, 26) }
      })

      var played = []
      svc.dropFaceChanged.connect(function() {
        if (svc.dropFace) played.push(svc.dropFace.avatar)
      })

      var j1 = { key: "bot:Doktor:1", app: "orca", avatar: "Doktor", worker: false, name: "Doktor", text: "Prvi", ms: 5000 }
      var j2 = { key: "bot:Pregled:2", app: "orca", avatar: "Pregled", worker: false, name: "Pregled", text: "Drugi", ms: 6000 }

      // Two agents finish in the same wave -> first plays, second stays queued, then plays next
      svc.buffer = [{ k: "done", job: j1 }, { k: "done", job: j2 }]
      svc.flush()

      verify(svc.dropping)
      compare(svc.dropKind, "done")
      compare(played.length, 1)
      compare(played[0], "Doktor")
      verify(svc.pending.done && svc.pending.done.jobs.length === 1)
      compare(svc.pending.done.jobs[0].key, "bot:Pregled:2")

      tryCompare(played, "length", 2, 1000)
      compare(svc.dropKind, "done")
      compare(played[1], "Pregled")
      verify(!svc.pending.done)
      tryCompare(svc, "dropping", false, 1000)

      // Alert takes precedence over queued drops
      var ask = { key: "bot:Doktor:ask1", app: "orca", avatar: "Doktor", name: "Doktor", kind: "need", text: "Pitanje", ask: "Što?" }
      svc.rawWait = [ask]
      svc.applyWait()
      svc.buffer = [{ k: "done", job: j1 }, { k: "alert", job: ask }]
      svc.flush()
      verify(svc.shown && svc.shown.k === "alert")
      verify(!svc.dropping)
      svc.shown = null
      svc.rawWait = []
      svc.applyWait()
      tryCompare(svc, "dropping", false, 1000)

      // Quiet clears queued drops
      svc.buffer = [{ k: "start", job: j1 }, { k: "start", job: j2 }]
      svc.flush()
      verify(svc.dropping)
      verify(svc.pending.start && svc.pending.start.jobs.length === 1)
      svc.toggleQuiet()
      svc.pump()
      verify(!svc.pending.start)

      svc.destroy()
      wait(0)
      Style.durationScale = prevScale
      Style.reduceMotion = prevReduce
    }

    function test_4_beat_stops_when_hidden_and_no_hidden_or_duplicate_limit_bars() {
      var prevReduce = Style.reduceMotion
      Style.reduceMotion = false

      var otok = mockOtokComp.createObject(root, {
        limits: [
          { group: "Claude", short: "5h", pct: 10, stale: false, resets: "3 h" },
          { group: "Gemini", short: "5h", pct: 97, stale: false, resets: "1 h" } // 3 % left -> <= 5 %
        ]
      })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(30)

      var otherCol = findByName(view, "otherLimitsCol")
      var otherRep = findByName(otherCol, "otherLimitsRepeater")
      verify(otherCol && otherRep)

      // While collapsed (moreLimits === false): no LimitBar instantiated in otherLimitsCol, no Beat running
      verify(!view.moreLimits)
      compare(otherRep.count, 0)
      compare(findAllByName(otherCol, "limitBar").length, 0)
      compare(findAllByName(view, "limitBar").length, 1)
      var initialBeats = findAllByName(view, "limitBeat")
      compare(initialBeats.length, 1)
      verify(!initialBeats[0].beating)

      // Expand -> Gemini 3 % LimitBar is instantiated and its Beat starts pulsing
      view.moreLimits = true
      wait(30)
      compare(otherRep.count, 1)
      var otherBars = findAllByName(otherCol, "limitBar")
      compare(otherBars.length, 1)
      var geminiBar = otherBars[0]
      var geminiBeat = findByName(geminiBar, "limitBeat")
      verify(geminiBeat !== null)
      verify(geminiBar.visible)
      verify(geminiBeat.beating)
      tryVerify(function() { return geminiBeat.value > 0 }, 500)

      // Hide limit -> Beat stops and resets value to 0
      geminiBar.visible = false
      wait(20)
      verify(!geminiBeat.beating)
      compare(geminiBeat.value, 0)

      // Show again -> Beat resumes, then collapse -> otherLimitsCol destroys delegates
      geminiBar.visible = true
      wait(20)
      verify(geminiBeat.beating)
      view.moreLimits = false
      wait(20)
      compare(otherRep.count, 0)
      compare(findAllByName(otherCol, "limitBar").length, 0)

      // When mainLimits.length === 0 (even with moreLimits === true): no duplicates in otherLimitsCol
      view.moreLimits = true
      otok.limits = [
        { group: "Gemini", short: "5h", pct: 97, stale: false, resets: "1 h" },
        { group: "Claude Google", short: "7d", pct: 20, stale: false, resets: "5 d" }
      ]
      wait(20)
      compare(view.mainLimits.length, 0)
      compare(otherRep.count, 0)
      compare(findAllByName(otherCol, "limitBar").length, 0)
      compare(findAllByName(view, "limitBar").length, 2)

      view.destroy()
      wait(0)
      otok.destroy()
      Style.reduceMotion = prevReduce
    }
  }
}
