import QtQuick
import QtTest
import Quickshell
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
      property string githubIcon: ""
      property string orcaIcon: ""
      property var quickCalls: []
      property var toggleAllCalls: []
      property var picks: ({})
      property string replyKey: ""
      property string pinKey: ""
      property string talked: ""
      property bool keys: false
      property bool looking: true
      property color attention: "#FF5A1F"

      function dim(p) { return Util.alpha(Commons.Color.popups.text, p) }
      function ink(c) { return c }
      function isMainLimit(l) { return l.group === "Claude" || l.group === "Claude Fable" }
      function percent(n) { return n + "\u202F%" }
      function limitLabel(l) { return l.group.replace("Claude Google", "Google").replace("Claude Fable", "Fable") + (l.short === "5h" ? " 5 h" : " tj.") }
      function limitLeft(l) { return Math.max(0, 100 - l.pct) }
      function limitTint(left) { return left <= 5 ? Commons.Color.urgent : left <= 20 ? Commons.Color.warning : Commons.Color.accent }
      function windowLeft(l) { return 50 }
      function renewsIn(l) { return l.resets || "2 h" }
      function duration(ms) { return Math.max(1, Math.round(ms / 60000)) + " min" }
      function brief(t, m) { return String(t || "").slice(0, m) }
      function doneAbout(j) { return (j.text || "") + " · " + duration(j.ms || 0) }
      function canTalk(j) { return j.app === "orca" && /^bot:/.test(j.key || "") && !!j.chat }
      function talk(j) { return Object.assign({}, j, { key: "done:" + j.key, to: j.chat, options: [], about: "" }) }
      function appIcon(j) { return "" }
      function openJob(j) {}
      function openPr(j) {}
      function seenPr(j) {}
      function quick(w) { quickCalls = quickCalls.concat([w]) }
      function toggleAll(screen, there) { toggleAllCalls = toggleAllCalls.concat([[screen, there]]) }
      function toggleQuiet() {}
      function settleAll() {}
      function peekAt(j) {}
      function unpeek() {}
      function passBy(j) {}
      function copy(j) {}
      function startReply(j) {}
      function snooze(j) {}
      function pin(j) {}
      function settle(j, o) {}
    }
  }

  Component {
    id: limitsRowComp
    LimitsRow {
      width: 360
    }
  }

  Component {
    id: musicComp
    Music {
      width: 360
    }
  }

  Component {
    id: islandRowComp
    IslandRow {
      width: 360
      live: false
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

    function test_5_overview_five_quick_icons_and_service_quick_actions() {
      var iconA = String(Qt.resolvedUrl("../assets/Doktor.png"))
      var iconB = String(Qt.resolvedUrl("../assets/Dizajner.png"))
      var iconC = String(Qt.resolvedUrl("../assets/Pomocnik.png"))
      var iconD = String(Qt.resolvedUrl("../assets/Pregled.png"))
      var otok = mockOtokComp.createObject(root, {
        claudeIcon: iconA,
        githubIcon: iconB,
        orcaIcon: iconC,
        ampIcon: iconD
      })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)

      var row = findByName(view, "quickRow")
      verify(row !== null)
      var expected = [
        { name: "quickClaudeNew", tip: "Nova Claude sesija", glyph: "✻", action: "claude-new", image: iconA },
        { name: "quickClaude", tip: "Claude Desktop", glyph: "✻", action: "claude", image: iconA },
        { name: "quickGithub", tip: "GitHub Desktop", glyph: "\u{F02A4}", action: "github", image: iconB },
        { name: "quickOrca", tip: "Orca", glyph: "O", action: "orca", image: iconC },
        { name: "quickAmp", tip: "Amp", glyph: "\u{F0415}", action: "amp", image: iconD }
      ]
      compare(row.children.length, 5)
      for (var i = 0; i < expected.length; i++) {
        var chip = row.children[i]
        compare(chip.objectName, expected[i].name)
        compare(chip.tip, expected[i].tip)
        compare(chip.glyph, expected[i].glyph)
        compare(chip.image, expected[i].image)
        chip.clicked()
      }
      compare(otok.quickCalls, ["claude-new", "claude", "github", "orca", "amp"])

      view.destroy()
      wait(0)
      otok.destroy()

      // Verify real Service.qml quick(), githubIcon and isMainLimit()
      var svc = loadRealService()
      svc.demo = false
      compare(svc.githubIcon, "file:///usr/share/icons/hicolor/256x256/apps/github-desktop.png")
      verify(svc.isMainLimit({ group: "Claude" }))
      verify(svc.isMainLimit({ group: "Claude Fable" }))
      verify(!svc.isMainLimit({ group: "Gemini" }))
      verify(!svc.isMainLimit({ group: "Claude Google" }))
      verify(svc.spaceAdmin === undefined)
      verify(svc.spaceOtok === undefined)

      Quickshell.execLog = []
      svc.quick("claude-new")
      svc.quick("claude")
      svc.quick("github")
      svc.quick("orca")
      svc.quick("amp")
      compare(Quickshell.execLog.length, 5)
      verify(Quickshell.execLog[0][1].endsWith("/claude-window.sh") && Quickshell.execLog[0][2] === "new")
      verify(Quickshell.execLog[1][1].endsWith("/claude-window.sh") && Quickshell.execLog[1][2] === "focus")
      verify(Quickshell.execLog[2][1].endsWith("/github-window.sh") && Quickshell.execLog[2][2] === "focus")
      verify(Quickshell.execLog[3][1].endsWith("/orca-window.sh") && Quickshell.execLog[3][2] === "focus")
      verify(Quickshell.execLog[4][1].endsWith("/amp-window.sh") && Quickshell.execLog[4][2] === "focus")
      Quickshell.execLog = []

      svc.destroy()
      wait(0)
    }

    function test_6_limits_row_claude_only_plus_badge_and_fallback() {
      var otok = mockOtokComp.createObject(root, { limits: makeLimits() })
      var lrow = limitsRowComp.createObject(root, { otok: otok })
      wait(20)

      // 3 Claude/Fable rings + "+2" badge for Gemini 5h (99 %) and Gemini tj. (100 %)
      compare(lrow.shownLimits.length, 3)
      compare(lrow.otherLimits.length, 2)
      verify(lrow.hasMore)
      verify(!lrow.otherLow)
      compare(lrow.otherTip, "Gemini 5 h 99\u202F% · tj. 100\u202F%")
      compare(findAllByName(lrow, "limitRing").length, 3)

      var wrap = findByName(lrow, "moreLimitsWrap")
      var badge = findByName(lrow, "moreLimitsBadge")
      var badgeText = findByName(lrow, "moreLimitsText")
      var badgeTip = findByName(lrow, "moreLimitsTip")
      verify(wrap && wrap.visible)
      verify(badge && badgeText && badgeTip)
      compare(badgeText.text, "+2")
      compare(badgeTip.text, "Gemini 5 h 99\u202F% · tj. 100\u202F%")
      compare(String(badgeText.color), String(otok.dim(0.75)))
      var wantedCollapsed = lrow.wanted

      // Clicking badge opens full overview via toggleAll("", false)
      mouseClick(badge, badge.width / 2, badge.height / 2)
      wait(10)
      compare(otok.toggleAllCalls.length, 1)
      compare(otok.toggleAllCalls[0], ["", false])

      // Warning color and bounded tooltip when all 3 non-Claude limits are present on a 360 px card
      otok.limits = [
        { group: "Claude", short: "5h", pct: 7, stale: false, resets: "3 h" },
        { group: "Claude", short: "7d", pct: 96, stale: false, resets: "2 d" },
        { group: "Claude Fable", short: "7d", pct: 56, stale: false, resets: "4 d" },
        { group: "Gemini", short: "5h", pct: 0, stale: false, resets: "4 h" },
        { group: "Gemini", short: "7d", pct: 0, stale: false, resets: "6 d" },
        { group: "Claude Google", short: "7d", pct: 85, stale: false, resets: "1 d" }
      ]
      wait(10)
      compare(lrow.otherLimits.length, 3)
      compare(badgeText.text, "+3")
      compare(lrow.otherMinRest, 15)
      verify(lrow.otherLow)
      compare(String(badgeText.color), String(otok.ink(Commons.Color.warning)))
      compare(lrow.otherTip, "Gemini 5 h 100\u202F% · tj. 100\u202F% · Google tj. 15\u202F%")
      verify(badgeTip.width <= 340, "moreTip width (" + badgeTip.width + ") prelazi 340 px")
      verify(badgeTip.mapToItem(lrow, 0, 0).x >= 0, "moreTip izlazi lijevo (x=" + badgeTip.mapToItem(lrow, 0, 0).x + ")")

      // Even an extra-long hidden limits list stays clamped inside 340 px and x >= 0
      otok.limits = [
        { group: "Claude", short: "5h", pct: 7, stale: false },
        { group: "Gemini", short: "5h", pct: 0, stale: false },
        { group: "Gemini", short: "7d", pct: 0, stale: false },
        { group: "Claude Google", short: "5h", pct: 10, stale: false },
        { group: "Claude Google", short: "7d", pct: 15, stale: false },
        { group: "Vrlo dugi naziv limita", short: "7d", pct: 20, stale: false }
      ]
      wait(10)
      verify(badgeTip.width <= 340, "clamped moreTip width (" + badgeTip.width + ") prelazi 340 px")
      verify(badgeTip.mapToItem(lrow, 0, 0).x >= 0, "clamped moreTip izlazi lijevo (x=" + badgeTip.mapToItem(lrow, 0, 0).x + ")")

      // Urgent color when <= 5 % left (pct = 97 -> 3 % left)
      otok.limits = [
        { group: "Claude", short: "5h", pct: 10, stale: false },
        { group: "Gemini", short: "5h", pct: 97, stale: false }
      ]
      wait(10)
      compare(lrow.otherMinRest, 3)
      verify(lrow.otherLow)
      compare(String(badgeText.color), String(otok.ink(Commons.Color.urgent)))

      // Stale low hidden limit does not trigger warning color
      otok.limits = [
        { group: "Claude", short: "5h", pct: 10, stale: false },
        { group: "Gemini", short: "5h", pct: 97, stale: true }
      ]
      wait(10)
      compare(lrow.otherMinRest, -1)
      verify(!lrow.otherLow)
      compare(String(badgeText.color), String(otok.dim(0.75)))

      // 5 non-Claude limits take more wanted width than 3 Claude + "+2"
      otok.limits = [
        { group: "Gemini", short: "5h", pct: 1, stale: false },
        { group: "Gemini", short: "7d", pct: 2, stale: false },
        { group: "Claude Google", short: "5h", pct: 3, stale: false },
        { group: "Claude Google", short: "7d", pct: 4, stale: false },
        { group: "Ostali", short: "7d", pct: 5, stale: false }
      ]
      wait(10)
      verify(lrow.wanted > wantedCollapsed)

      // Fallback without Claude limits: shows other limits directly, hides "+N"
      otok.limits = [
        { group: "Gemini", short: "5h", pct: 1, stale: false },
        { group: "Claude Google", short: "7d", pct: 5, stale: false }
      ]
      wait(10)
      compare(lrow.mainLimits.length, 0)
      compare(lrow.shownLimits.length, 2)
      verify(!lrow.hasMore)
      verify(!wrap.visible)
      compare(findAllByName(lrow, "limitRing").length, 2)

      lrow.destroy()
      wait(0)
      otok.destroy()
    }

    function test_7_music_uses_clipping_rectangle_and_island_row_done_big_works() {
      var otok = mockOtokComp.createObject(root, {
        music: {
          trackTitle: "Test pjesma",
          trackArtist: "Izvođač",
          identity: "Spotify",
          trackArtUrl: "",
          isPlaying: true,
          canGoPrevious: true,
          canTogglePlaying: true,
          canGoNext: true,
          previous: function() {},
          togglePlaying: function() {},
          next: function() {}
        }
      })
      var music = musicComp.createObject(root, { otok: otok })
      wait(20)

      var art = findByName(music, "musicArt")
      verify(art !== null)
      verify(String(art).indexOf("ClippingRectangle") === 0, "musicArt mora biti ClippingRectangle, dobiveno: " + String(art))
      verify(art.radius > 0)
      compare(art.radius, Style.space(9))
      compare(art.width, Style.space(34))
      compare(art.height, Style.space(34))

      music.destroy()
      wait(0)

      // Verify live big "done" row in IslandRow.qml still works cleanly after dead-branch cleanup
      var doneRow = islandRowComp.createObject(root, {
        otok: otok,
        kind: "done",
        big: true,
        jobs: [{
          key: "bot:Doktor:11111111-2222-3333-4444-555555555555",
          app: "orca",
          chat: "11111111-2222-3333-4444-555555555555",
          name: "Doktor",
          text: "Pregled gotov",
          said: "Sve je prošlo uredno.",
          ms: 120000
        }]
      })
      wait(20)
      verify(doneRow.clickable)
      verify(doneRow.talks)
      verify(doneRow.height > 0)

      doneRow.destroy()
      wait(0)
      otok.destroy()
    }
  }
}
