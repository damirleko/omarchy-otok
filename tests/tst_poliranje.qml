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
      property var activeTools: []
      property var wait: []
      property var music: null
      property var clock: null
      property var film: ({ some: false, rec: 0, recTime: "", reminders: [] })
      property var replies: ({})
      property string typingKey: ""
      property bool hushed: false
      property int longMs: 30 * 60000
      property color waitColor: "#FF5A1F"
      property color filledInk: "#0F1215"
      property color capsule: "#000000"
      property color cardGround: "#C70F1215"
      property string limitsMode: "left"
      readonly property bool limitsUsed: limitsMode === "used"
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
      property var jots: []
      property double dayStart: 1765580400000
      property var jotted: []
      property var ticked: []
      property bool jotStarted: false
      property string typed: ""
      function startJot() { jotStarted = true; typingKey = "jot" }
      function jot(t) { jotted = jotted.concat([t]) }
      function tick(n) { ticked = ticked.concat([n.id]) }
      function leaveField(t) { typingKey = "" }

      function dim(p) { return Util.alpha(Commons.Color.popups.text, p) }
      function ink(c) { return c }
      function isMainLimit(l) { return l.provider === "claude" || l.group === "Claude" || l.group === "Claude Fable" }
      function percent(n) { return n + "\u202F%" }
      function limitLabel(l) {
        var g = String(l.group || "").replace("Claude Google", "Google").replace("Claude Fable", "Fable")
        var u = l.rowLabel ? (l.rowLabel === "Tj." ? "tj." : l.rowLabel) : (l.short === "5h" ? "5 h" : "tj.")
        return g === u ? g : (g + " " + u)
      }
      function limitLeft(l) { return Math.max(0, 100 - l.pct) }
      function limitShown(l) { return limitsUsed ? Math.max(0, Math.min(100, l.pct)) : limitLeft(l) }
      function toggleLimitsMode() { limitsMode = limitsUsed ? "left" : "used"; return limitsMode }
      function runsOut(l) { return !!l && !!l.forecast && String(l.forecast.text || "") !== "" }
      function limitTint(left) { return left <= 5 ? Commons.Color.urgent : left <= 20 ? Commons.Color.warning : Commons.Color.accent }
      function renewsIn(l) { return l.resets || "2 h" }
      function duration(ms) { return Math.max(1, Math.round(ms / 60000)) + " min" }
      function brief(t, m) { return String(t || "").slice(0, m) }
      function doneAbout(j) { return (j.text || "") + " · " + duration(j.ms || 0) }
      function canTalk(j) { return j.app === "orca" && /^bot:/.test(j.key || "") && !!j.chat }
      function talk(j) { return Object.assign({}, j, { key: "done:" + j.key, to: j.chat, options: [], about: "" }) }
      function appIcon(j) { return "" }
      function openLabel(j, pr) { return pr ? "Otvori PR" : "Otvori chat" }
      property var openedJobs: []
      function openJob(j) { openedJobs = openedJobs.concat([j]) }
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
    id: ampIconComp
    AmpIcon {}
  }

  Component {
    id: agentDropComp
    AgentDrop {}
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
        list.push({ id: "w" + i, kind: "work", jobs: [{ key: "w" + i, name: "Agent " + i, text: "Posao " + i, app: "amp", since: 1765642700000 }] })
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

    // 1.69.0: the "roomy" rule (done jobs moved between the columns by how many workers there were) is gone: the line of
    // the day is always on the right. What is left to guard: who is first (no rule above it) in each column.
    function test_1_amp_hides_when_idle_and_first_rules() {
      var otok = mockOtokComp.createObject(root, {
        limits: makeLimits(),
        doneToday: [{ at: 1765640000000, name: "Doktor", text: "Zadatak", ms: 120000 }]
      })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)

      // Idle Amp + limits + one job -> ampPart hidden, the line of the day is first on the right, the limits have a rule
      verify(!view.hasAmp)
      var ampPart = findByName(view, "ampPart")
      var prsPart = findByName(view, "prsPart")
      var limitsPart = findByName(view, "limitsPart")
      var timelinePart = findByName(view, "timelinePart")
      verify(ampPart && !ampPart.visible)
      verify(prsPart && !prsPart.visible)
      verify(limitsPart && limitsPart.visible)
      verify(timelinePart && timelinePart.visible)
      verify(timelinePart.first)
      verify(!findByName(timelinePart, "partRule").visible)
      verify(!limitsPart.first)
      verify(findByName(limitsPart, "partRule").visible)
      var jotPart = findByName(view, "jotPart")
      verify(jotPart.first, "bez PR-ova Zapiši je prvi na lijevoj strani")

      // Add an open PR -> it stands on the left ABOVE Zapiši (first, no rule); Zapiši gets the rule; the right is unchanged
      otok.openPrs = makePrs()
      wait(10)
      verify(prsPart.visible)
      verify(prsPart.first)
      verify(!findByName(prsPart, "partRule").visible)
      verify(!jotPart.first)
      verify(findByName(jotPart, "partRule").visible)
      wait(30)
      var jotPos = jotPart.mapToItem(view, 0, 0)
      var prsPos = prsPart.mapToItem(view, 0, 0)
      compare(prsPos.x, jotPos.x)  // the same column as Zapiši
      verify(prsPos.y < jotPos.y)
      verify(prsPos.x < view.leftWidth)
      verify(timelinePart.first)

      // Workers do not move the line of the day: they are its first rows, and it stays first
      view.rows = makeWorkRows(3)
      wait(10)
      verify(timelinePart.visible && timelinePart.first)
      compare(findAllByName(view, "workRow").length, 3)

      // Activate an Amp orb -> ampPart appears with first=true, the line of the day gets a rule
      otok.ampOrbs = [{ key: "amp:1", app: "amp", exec: "orb", name: "Amp", topic: "Test nit", text: "Radi" }]
      wait(10)
      verify(view.hasAmp)
      verify(ampPart.visible)
      verify(ampPart.first)
      verify(!findByName(ampPart, "partRule").visible)
      verify(!timelinePart.first)
      verify(findByName(timelinePart, "partRule").visible)

      // Nothing at all on the right -> an empty line of the day is not shown
      view.rows = []
      otok.ampOrbs = []
      otok.openPrs = []
      otok.limits = []
      otok.doneToday = []
      wait(10)
      verify(!view.hasAmp)
      verify(!timelinePart.visible, "prazna crta se ne pokazuje")

      view.destroy()
      wait(0)
      otok.destroy()
    }

    // 1.69.0: the limits are rings; the other (non-Claude) ones stand in the same row when they fit and are folded into
    // "+N" (as before) only when they do not. The first part checks the row, the rest the fold with many accounts.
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
      verify(view.othersInline, "malo drugih prstenova stane u isti red")
      verify(!findByName(view, "moreLimitsRow").visible)
      compare(findAllByName(view, "limitRing").length, 6, "svaki limit je prsten u istom redu")
      view.destroy()

      // Many accounts do not fit in one row: the others fold into the row "+N" and open on a click, as before
      var many = makeLimits()
      ;["Codex", "Cursor", "Mistral", "Grok", "Copilot", "Llama", "Qwen", "Kimi"].forEach(function(n) {
        many.push({ group: n, short: "5h", pct: 40, stale: false, resets: "1 h" })
      })
      otok.limits = many
      view = overviewComp.createObject(root, { otok: otok })
      wait(20)
      verify(!view.othersInline, "mnogo računa ne stane")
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

    function test_8_amp_thread_in_orb_or_runner_drops_only_its_icon() {
      var prevReduce = Style.reduceMotion
      Style.reduceMotion = false
      var svc = loadRealService()
      svc.demo = true
      var id = "T-01a26112-c1b5-77c2-b557-fc45ee5228df"
      function face(extra) {
        svc.drop(Object.assign({ key: "amp:" + id, app: "amp", avatar: "", chat: id }, extra), "start", "DP-1")
        return svc.dropFace.amp
      }
      compare(face({ exec: "orb" }).shape, "orb")
      compare(face({ exec: "orb" }).id, id)
      compare(face({ exec: "runner" }).shape, "cube")
      verify(!face({ exec: "space" }))
      verify(!face({ exec: "" }))
      verify(!face({ app: "claude", exec: "orb" }))
      svc.destroy()
      wait(0)
      Style.reduceMotion = prevReduce
    }

    function test_9_agent_drop_shows_the_icon_alone_turning_then_still() {
      var ball = agentDropComp.createObject(root, { at: 440, life: 0, d: { avatar: "", amp: { id: "T-01a26112-c1b5-77c2-b557-fc45ee5228df", shape: "cube" } } })
      var icon = findByName(ball, "dropAmp")
      verify(icon && icon.visible)
      for (var name of ["dropFace", "dropRing", "dropCheck"]) {
        var other = findByName(ball, name)
        verify(other && !other.visible, name)
      }
      compare(icon.yaw, 0)
      ball.life = 1000
      verify(Math.abs(icon.yaw - Math.PI / 4) < 0.001)  // one turn in 8 s, as in Amp

      ball.done = true
      compare(icon.yaw, 0)
      for (var n of ["dropRing", "dropCheck", "dropClosing", "dropGlow"]) verify(!findByName(ball, n).visible, n)
      var glow = findByName(ball, "dropAmpGlow")
      verify(glow.visible && glow.opacity > 0)
      ball.life = 1400
      compare(glow.opacity, 0)  // once

      // Other agents as before.
      ball.d = { avatar: "Doktor" }
      ball.done = false
      verify(!icon.visible)
      verify(findByName(ball, "dropFace").visible)
      verify(findByName(ball, "dropRing").visible)
      ball.destroy()
    }

    function test_10_heads_of_orbs_and_runner_carry_the_first_thread() {
      var orb = "T-01a26112-c1b5-77c2-b557-fc45ee5228df"
      var otok = mockOtokComp.createObject(root, {
        ampOrbs: [{ key: "amp:" + orb, app: "amp", chat: orb, exec: "orb", name: "Amp", avatar: "", text: "x", since: 1765642000000 }]
      })
      var view = overviewComp.createObject(root, { otok: otok, live: false })
      wait(10)
      var orbs = findByName(view, "orbsIcon"), runner = findByName(view, "runnerIcon")
      verify(orbs && runner)
      compare(orbs.thread, orb)
      compare(orbs.shape, "orb")
      compare(orbs.width, 13)
      verify(!Qt.colorEqual(orbs.color, Commons.Color.popups.text))
      compare(runner.thread, "")
      compare(runner.shape, "cube")
      verify(Qt.colorEqual(runner.color, Commons.Color.popups.text))
      view.destroy()
      wait(0)
      otok.destroy()
    }

    function test_11_circles_hold_each_threads_own_icon_and_a_free_place_a_faded_one() {
      var one = "T-01a26112-c1b5-77c2-b557-fc45ee5228df", two = "T-00000000-0000-0000-0000-000000000000"
      var job = function(id) { return { key: "amp:" + id, app: "amp", chat: id, exec: "orb", name: "Amp", avatar: "", text: "x", since: 1765642000000 } }
      var otok = mockOtokComp.createObject(root, { ampOrbs: [job(one)], ampRunner: [job(two)] })
      var view = overviewComp.createObject(root, { otok: otok, live: false })
      wait(10)
      var icons = findAllByName(view, "placeIcon")
      compare(icons.map(function(i) { return i.thread }), [one, "", two])
      compare(icons.map(function(i) { return i.shape }), ["orb", "orb", "cube"])
      compare(icons[0].opacity, 1)
      verify(icons[1].opacity < 0.5)
      view.destroy()
      wait(0)
      otok.destroy()
    }

    // The compact icon, as in Amp's list of threads: 1.2 in its box of 24 (0.92 is Amp's large one).
    function test_12_icon_lines_are_as_thick_as_the_compact_ones() {
      var icon = ampIconComp.createObject(root, { thread: "T-00000000-0000-0000-0000-000000000000", shape: "cube" })
      var shapes = icon.children[0].children, paths = []
      for (var i = 0; i < shapes.length; i++) if (shapes[i].data && shapes[i].data[0] && shapes[i].data[0].strokeWidth !== undefined) paths.push(shapes[i].data[0])
      compare(paths.length, 12)
      for (var p of paths) compare(p.strokeWidth, 1.2)
      icon.destroy()
    }

    function test_13_pill_rhythm_follows_the_state_of_the_job() {
      var svc = loadRealService()
      compare(svc.rhythm({ k: "work", alarm: "" }, { tone: "#123456" }, null).kind, "work")
      compare(svc.rhythm({ k: "wait", alarm: "a" }, { job: { kind: "need" } }, null).kind, "ask")
      compare(svc.rhythm({ k: "wait", alarm: "a" }, { job: { kind: "error" } }, null).kind, "error")
      compare(svc.rhythm({ k: "pr", alarm: "p" }, { job: {} }, null).kind, "error")  // failed checks
      compare(svc.rhythm({ k: "pr", alarm: "" }, { job: {} }, null).kind, "work")  // checks that run
      compare(svc.rhythm({ k: "idle", alarm: "" }, {}, { id: "done:x" }).kind, "done")
      compare(svc.rhythm({ k: "idle", alarm: "" }, {}, null).kind, "")
      svc.destroy()
      wait(0)
    }

    function test_14_rhythm_dots_and_faces_follow_live_and_the_capsule() {
      var r = Qt.createQmlObject('import QtQuick; import "../"; Rhythm { kind: "ask"; live: false }', root, "rhythm.qml")
      var dots = r.children.filter(function(c) { return c.hasOwnProperty("size") })[0]
      verify(dots)
      verify(!dots.live)  // covered: the dots must not keep blinking
      r.live = true
      verify(dots.live)
      r.destroy()
      // A face cuts its ring in the color of what is behind it, not in the theme's own.
      var f = Qt.createQmlObject('import QtQuick; import "../"; MiniFace { cut: "#000000"; d: ({ avatar: "", tone: "#ff0000" }) }', root, "face.qml")
      compare(String(f.cut), "#000000")
      f.destroy()
      wait(0)
    }

    // Light theme (Damir, 15.12.2026.): the calm dot was 1.4:1 on the capsule; darker and fuller, the dark theme stays as it was.
    function test_22_dots_are_darker_and_fuller_on_a_light_theme() {
      var oldBackground = Commons.Color.background
      var d = Qt.createQmlObject('import QtQuick; import "../"; Dots { ink: "#FF5A1F"; live: false }', root, "dots.qml")
      var dot = function() { return d.children.filter(function(c) { return c.hasOwnProperty("radius") })[0] }
      Commons.Color.background = "#08090A"
      compare(dot().opacity, 0.3)
      compare(String(dot().color), "#ff5a1f")
      Commons.Color.background = "#eff1f5"
      verify(dot().opacity >= 0.6)
      verify(dot().color.hslLightness < 0.35)  // #FF5A1F is 0.56
      Commons.Color.background = oldBackground
      d.destroy()
      wait(0)
    }

    // 1.69.0: a limit is a ring (its own Beat, "limitBeat" in LimitRing); the bars (LimitBar) remain only for the other
    // accounts folded into "+N" and opened on a click. The Beat stops when it is not seen; no hidden or duplicate limit.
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

      // Both fit in the row: two rings, no bar, only the Gemini ring beats
      var otherCol = findByName(view, "otherLimitsCol")
      var otherRep = findByName(otherCol, "otherLimitsRepeater")
      verify(otherCol && otherRep)
      verify(view.othersInline)
      compare(otherRep.count, 0)
      compare(findAllByName(view, "limitBar").length, 0)
      var rings = findAllByName(view, "limitRing")
      compare(rings.length, 2)
      var beats = findAllByName(view, "limitBeat")
      compare(beats.length, 2)
      var gemini = rings.filter(function(r) { return r.modelData.group === "Gemini" })[0]
      var geminiBeat = findByName(gemini, "limitBeat")
      verify(geminiBeat.beating)
      tryVerify(function() { return geminiBeat.value > 0 }, 500)
      compare(beats.filter(function(b) { return b.beating }).length, 1, "samo 3 % lupa")

      // Not on the screen -> the Beat stops and its value goes back to 0
      gemini.onScreen = false
      wait(20)
      verify(!geminiBeat.beating)
      compare(geminiBeat.value, 0)
      gemini.onScreen = true
      wait(20)
      verify(geminiBeat.beating)

      // Many accounts do not fit: the others fold; collapsed there is no bar, expanded one bar for each of them
      var many = [{ group: "Claude", short: "5h", pct: 10, stale: false, resets: "3 h" },
                  { group: "Gemini", short: "5h", pct: 97, stale: false, resets: "1 h" }]
      ;["Codex", "Cursor", "Mistral", "Grok", "Copilot", "Llama", "Qwen", "Kimi"].forEach(function(n) {
        many.push({ group: n, short: "5h", pct: 40, stale: false, resets: "1 h" })
      })
      otok.limits = many
      wait(30)
      verify(!view.othersInline)
      verify(!view.moreLimits)
      compare(otherRep.count, 0)
      compare(findAllByName(view, "limitBar").length, 0)
      compare(findAllByName(view, "limitRing").length, 1, "samo Claude")
      view.moreLimits = true
      wait(30)
      compare(otherRep.count, 9)
      var otherBars = findAllByName(otherCol, "limitBar")
      compare(otherBars.length, 9)
      var geminiBar = otherBars.filter(function(b) { return findByName(b, "limitBeat").beating })[0]
      verify(geminiBar !== undefined && geminiBar.visible)
      var barBeat = findByName(geminiBar, "limitBeat")
      tryVerify(function() { return barBeat.value > 0 }, 500)

      // Hide the bar -> Beat stops and resets value to 0; show again -> it resumes; collapse -> the delegates are gone
      geminiBar.visible = false
      wait(20)
      verify(!barBeat.beating)
      compare(barBeat.value, 0)
      geminiBar.visible = true
      wait(20)
      verify(barBeat.beating)
      view.moreLimits = false
      wait(20)
      compare(otherRep.count, 0)
      compare(findAllByName(otherCol, "limitBar").length, 0)

      // When mainLimits.length === 0 (even with moreLimits === true): the others are rings, no bar, no duplicates
      view.moreLimits = true
      otok.limits = [
        { group: "Gemini", short: "5h", pct: 97, stale: false, resets: "1 h" },
        { group: "Claude Google", short: "7d", pct: 20, stale: false, resets: "5 d" }
      ]
      wait(20)
      compare(view.mainLimits.length, 0)
      compare(otherRep.count, 0)
      compare(findAllByName(otherCol, "limitBar").length, 0)
      compare(findAllByName(view, "limitBar").length, 0)
      compare(findAllByName(view, "limitRing").length, 2)

      view.destroy()
      wait(0)
      otok.destroy()
      Style.reduceMotion = prevReduce
    }

    function test_5_overview_active_quick_icons_and_service_active_tools() {
      var iconA = String(Qt.resolvedUrl("../assets/Doktor.png"))
      var iconB = String(Qt.resolvedUrl("../assets/Dizajner.png"))
      var iconC = String(Qt.resolvedUrl("../assets/Pomocnik.png"))
      var iconD = String(Qt.resolvedUrl("../assets/Pregled.png"))
      var otok = mockOtokComp.createObject(root, {
        activeTools: [],
        claudeIcon: iconA,
        githubIcon: iconB,
        orcaIcon: iconC,
        ampIcon: iconD
      })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)

      // Empty activeTools -> no quick icons (1.69.0: the row is in the foot, on the left, and it is empty)
      var quickBar = findByName(view, "quickRow")
      var rep = findByName(view, "quickRepeater")
      verify(quickBar !== null && rep !== null)
      compare(quickBar.width, 0)
      compare(rep.count, 0)

      // Single active tool (orca) -> quickBar visible with only quickOrca
      otok.activeTools = ["orca"]
      wait(10)
      tryVerify(function() { return quickBar.width > 0 })
      compare(rep.count, 1)
      var orcaChip = findByName(view, "quickOrca")
      verify(orcaChip !== null)
      compare(orcaChip.tip, "Orca")
      compare(orcaChip.tipLeft, true)

      // All 5 active tools -> all 5 shown and clickable
      otok.activeTools = ["claude-new", "claude", "github", "orca", "amp"]
      wait(10)
      var expected = [
        { name: "quickClaudeNew", tip: "Nova Claude sesija", glyph: "✻", action: "claude-new", image: iconA },
        { name: "quickClaude", tip: "Claude Desktop", glyph: "✻", action: "claude", image: iconA },
        { name: "quickGithub", tip: "GitHub Desktop", glyph: "\u{F02A4}", action: "github", image: iconB },
        { name: "quickOrca", tip: "Orca", glyph: "O", action: "orca", image: iconC },
        { name: "quickAmp", tip: "Amp", glyph: "\u{F0415}", action: "amp", image: iconD }
      ]
      compare(rep.count, 5)
      for (var i = 0; i < expected.length; i++) {
        var chip = findByName(view, expected[i].name)
        verify(chip !== null, expected[i].name)
        compare(chip.tip, expected[i].tip)
        compare(chip.glyph, expected[i].glyph)
        compare(chip.image, expected[i].image)
        chip.clicked()
      }
      compare(otok.quickCalls, ["claude-new", "claude", "github", "orca", "amp"])

      view.destroy()
      wait(0)
      otok.destroy()

      // Verify real Service.qml quick(), activeTools, githubIcon and isMainLimit()
      var svc = loadRealService()
      svc.demo = false
      compare(svc.githubIcon, "file:///usr/share/icons/hicolor/256x256/apps/github-desktop.png")
      verify(svc.isMainLimit({ provider: "claude", group: "Claude" }))
      verify(svc.isMainLimit({ group: "Claude" }))
      verify(svc.isMainLimit({ group: "Claude Fable" }))
      verify(!svc.isMainLimit({ group: "Gemini" }))
      verify(!svc.isMainLimit({ group: "Claude Google" }))
      compare(svc.activeTools, [])
      // Installed + running Orca -> only orca
      svc.take({ active: [], wait: [], done: [], tools: { installed: { claude: true, github: true, orca: true, amp: true }, orcaUp: true } })
      compare(svc.activeTools, ["orca"])
      // Active Claude Desktop session + Amp thread -> claude-new, claude, orca, amp
      svc.take({
        active: [{ key: "cc:1", app: "claude", name: "Claude", since: 0 }, { key: "amp:1", app: "amp", name: "Amp", since: 0 }],
        wait: [], done: [],
        tools: { installed: { claude: true, github: true, orca: true, amp: true }, orcaUp: true }
      })
      compare(svc.activeTools, ["claude-new", "claude", "orca", "amp"])
      // Uninstalled tool is never shown even if active
      svc.take({
        active: [{ key: "amp:1", app: "amp", name: "Amp", since: 0 }],
        wait: [], done: [],
        tools: { installed: { claude: false, github: false, orca: false, amp: false }, orcaUp: true }
      })
      compare(svc.activeTools, [])
      // Direct demo override via activeTools in snapshot
      svc.demo = true
      svc.take({ active: [], wait: [], done: [], activeTools: ["github", "orca"] })
      compare(svc.activeTools, ["github", "orca"])
      svc.demo = false
      svc.demoTools = null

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

      // Two Claude accounts in LimitsRow: only active/primary account in rings, second account + Gemini in "+N"
      otok.limits = [
        { provider: "claude", accountId: "main", account: "Max", accountFull: "Claude Max", active: true, primary: true, group: "Claude", short: "5h", rowLabel: "5 h", pct: 20, stale: false },
        { provider: "claude", accountId: "main", account: "Max", accountFull: "Claude Max", active: true, primary: true, group: "Claude", short: "tj", rowLabel: "Tj.", pct: 95, stale: false },
        { provider: "claude", accountId: "claude-drugi", account: "Pro", accountFull: "Claude Pro", active: false, primary: false, paused: true, group: "Claude", short: "5h", rowLabel: "5 h", pct: 0, stale: true },
        { provider: "agy", accountId: "", account: "", active: true, group: "Gemini", short: "5h", rowLabel: "5 h", pct: 44, stale: false }
      ]
      wait(10)
      compare(lrow.shownLimits.length, 2)
      compare(lrow.otherLimits.length, 2)
      compare(badgeText.text, "+2")
      compare(lrow.otherTip, "Claude Pro 5 h 100\u202F% · Gemini 5 h 56\u202F%")
      // Switch to Potrošeno mode: shown percentages flip, colors stay based on limitLeft (95 % used = 5 % left -> urgent!)
      otok.toggleLimitsMode()
      wait(10)
      compare(lrow.otherTip, "Claude Pro 5 h 0\u202F% · Gemini 5 h 44\u202F%")
      var rings = findAllByName(lrow, "limitRing")
      compare(rings.length, 2)
      compare(rings[0].shown, 20)
      compare(rings[1].shown, 95)
      compare(String(rings[1].tone), String(Commons.Color.urgent))
      otok.toggleLimitsMode()
      wait(10)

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
      compare(art.radius, Style.space(11))
      compare(art.width, Style.space(44))
      compare(art.height, Style.space(44))

      // No length from the player: buttons only, no bar.
      verify(!findByName(music, "musicBar").visible)
      compare(findByName(music, "musicPlay").opacity, 0.8)
      verify(!findByName(music, "musicElapsed").visible)
      verify(!findByName(music, "musicTotal").visible)

      music.destroy()
      wait(0)

      // With a length: the bar, "3:12" left and "8:24" right of the buttons; a button the player lacks stays, faint.
      var otokTimed = mockOtokComp.createObject(root, {
        music: {
          trackTitle: "Test", isPlaying: false, lengthSupported: true, positionSupported: true,
          length: 504, position: 192, canGoPrevious: false, canTogglePlaying: true, canGoNext: false,
          togglePlaying: function() {}
        }
      })
      var timed = musicComp.createObject(root, { otok: otokTimed })
      wait(20)
      verify(findByName(timed, "musicBar").visible)
      compare(findByName(timed, "musicElapsed").text, "3:12")
      compare(findByName(timed, "musicTotal").text, "8:24")
      compare(timed.clock(3725), "1:02:05")
      compare(findByName(timed, "musicPrev").opacity, 0.35)
      verify(findByName(timed, "musicPrev").visible)
      timed.destroy()
      otokTimed.destroy()
      wait(0)

      // A live stream in Chrome: the greatest length there is (2 562 047 788 h). Only the time passed, no bar,
      // no length (Damir, 15.12.2026.: "2562047788:00:54" in the island).
      var otokLive = mockOtokComp.createObject(root, {
        music: {
          trackTitle: "Uživo", isPlaying: false, lengthSupported: true, positionSupported: true,
          length: 9223372036854.775, position: 54, canGoPrevious: false, canTogglePlaying: true, canGoNext: false,
          togglePlaying: function() {}
        }
      })
      var live = musicComp.createObject(root, { otok: otokLive })
      wait(20)
      verify(!live.timed && live.counting)
      verify(!findByName(live, "musicBar").visible)
      verify(!findByName(live, "musicTotal").visible)
      verify(findByName(live, "musicElapsed").visible)
      compare(findByName(live, "musicElapsed").text, "0:54")
      live.destroy()
      otokLive.destroy()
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

    function test_15_compose_removed_and_no_idle_row() {
      var otok = mockOtokComp.createObject(root, { limits: makeLimits() })
      var view = overviewComp.createObject(root, { otok: otok, rows: [] })
      wait(20)

      // 1.69.0: no "Miruje" row and no "Radi sada" head any more; idle is an empty line of the day, and that is not shown
      verify(!findByName(view, "idleWorkRow"))
      verify(!findByName(view, "workHead"))
      verify(!findByName(view, "timelinePart").visible)
      compare(findAllByName(view, "workRow").length, 0)

      // Working: the agent is the first row of the line of the day
      view.rows = makeWorkRows(1)
      wait(10)
      verify(findByName(view, "timelinePart").visible)
      compare(findAllByName(view, "workRow").length, 1)

      // Real Service.qml has no bot-compose properties or methods
      var svc = loadRealService()
      verify(svc.bots === undefined)
      verify(svc.newKey === undefined)
      verify(svc.startNew === undefined)
      verify(svc.sendNew === undefined)
      verify(svc.pickedBot === undefined)
      svc.nextAsk()  // must not throw when wait is empty
      svc.destroy()

      view.destroy()
      wait(0)
      otok.destroy()
    }

    // 1.69.0: the agent is a row of the line of the day ("sada"); its duration and last words are in the bubble on the mouse,
    // which belongs to the whole overview (rowTip), not to the row, so the row is not changed by it.
    function test_25_a_working_agent_is_one_line_of_its_task_and_the_last_words_are_in_the_tip() {
      var otok = mockOtokComp.createObject(root, { limits: makeLimits() })
      var long = "Vrlo dug zadatak koji nikako ne stane u jedan redak velikog pregleda otoka. ".repeat(3)
      var rows = makeWorkRows(3)
      rows[0].jobs[0].text = long
      rows[1].jobs[0].text = long
      rows[1].jobs[0].said = "Zadnja poruka agenta"
      var view = overviewComp.createObject(root, { otok: otok, rows: rows })
      wait(50)
      var all = findAllByName(view, "workRow")
      compare(all.length, 3)
      compare(findByName(all[1], "entryText").lineCount, 1)
      var tip = findByName(view, "rowTip")
      verify(!tip.visible, "the last words wait for the mouse")
      var height = all[1].height, under = all[2].y
      compare(height, all[2].height)  // a last message adds nothing to the row

      mouseMove(all[1], all[1].width / 2, all[1].height / 2)
      mouseMove(all[1], all[1].width / 2 + 3, all[1].height / 2 + 1)
      tryVerify(function() { return tip.visible })
      verify(tip.text.indexOf("Zadnja poruka agenta") >= 0)
      compare(all[1].height, height)
      compare(all[2].y, under)

      mouseClick(all[1], all[1].width / 2, all[1].height / 2)
      compare(otok.openedJobs.length, 1)
      compare(otok.openedJobs[0].key, "w1")

      mouseMove(all[2], all[2].width / 2, all[2].height / 2)
      mouseMove(all[2], all[2].width / 2 + 3, all[2].height / 2 + 1)
      tryVerify(function() { return tip.visible && tip.text.indexOf("Zadnja poruka agenta") < 0 })

      view.destroy()
      wait(0)
      otok.destroy()
    }

    function test_19_pill_shows_only_the_face_of_an_agent_but_keeps_pr_number() {
      // Damir, 14.12.2026.: no name next to the agent's face in the capsule; a PR keeps "PR #N".
      var p = Qt.createQmlObject('import QtQuick; import "../"; PillFace { live: false }', root, "pill.qml")
      p.face = { idle: false, line: { id: "a", icon: "face", avatar: "", tone: "#ff0000", name: "Claude" } }
      var names = findAllByName(p, "pillName")
      verify(names.length > 0)
      names.forEach(function(n) { compare(n.text, "") })
      var withFace = p.implicitWidth
      p.destroy()
      var q = Qt.createQmlObject('import QtQuick; import "../"; PillFace { live: false }', root, "pill2.qml")
      q.face = { idle: false, line: { id: "b", icon: "checks", name: "PR #19" } }
      verify(findAllByName(q, "pillName").some(function(n) { return n.text === "PR #19" }))
      verify(q.implicitWidth > withFace)
      q.destroy()
      wait(0)
    }

    function test_20_quick_note_field_and_the_newest_notes() {
      // Damir, 14.12.2026.: a field for a quick note into ~/Work/inbox.md, the newest open ones under it with a check.
      var otok = mockOtokComp.createObject(root, { limits: makeLimits(), jots: [
        { id: "2025-12-13 22:40 provjeriti mediji-m1", text: "provjeriti mediji-m1", at: "2025-12-13 22:40" },
        { id: "2025-12-12 18:10 pitati Karla", text: "pitati Karla", at: "2025-12-12 18:10" },
        { id: "2025-12-01 09:05 treća", text: "treća", at: "2025-12-01 09:05" },
        { id: "2025-11-30 09:05 četvrta", text: "četvrta", at: "2025-11-30 09:05" }] })
      otok.dayStart = new Date(2025, 11, 13).getTime()
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)
      verify(findByName(view, "jotPart").visible)  // always there, also with nothing in it
      var shown = findAllByName(view, "jotRow").filter(function(r) { return r.visible })
      // 1.69.0: three always; the 4th and 5th only when the left side is shorter than the right one (counted once, when it
      // opens), never making the card taller. There is no "jotMore" holder any more, the rows are one repeater.
      verify(!findByName(view, "jotMore"))
      verify(view.notesShown >= 3 && view.notesShown <= 5)
      compare(shown.length, Math.min(view.notesShown, otok.jots.length))
      // A taller right side (Amp orbs, runner and many limits) leaves room: the 4th and 5th come, in order, and tick off like the others.
      var five = otok.jots.concat([{ id: "2025-11-29 09:05 peta", text: "peta", at: "2025-11-29 09:05" }])
      var amp = function(n, exec) { return { key: "amp:t" + n, app: "amp", chat: "t" + n, exec: exec, name: "Amp", avatar: "", text: "x", since: 1765642000000 } }
      var accounts = []
      ;["a", "b", "c", "d"].forEach(function(id) {
        ;["5h", "tj", "ft"].forEach(function(sh) { accounts.push({ provider: "claude", accountId: id, account: id, active: true, group: "Claude", short: sh, rowLabel: sh, pct: 10, stale: false }) })
      })
      var roomy = mockOtokComp.createObject(root, { limits: accounts, jots: five,
        ampOrbs: [amp(1, "orb")], ampRunner: [amp(2, "runner"), amp(3, "runner")] })
      var tall = overviewComp.createObject(root, { otok: roomy })
      wait(50)
      compare(tall.notesShown, 5)
      compare(findAllByName(tall, "jotRow").filter(function(r) { return r.visible }).length, 5)
      findAllByName(tall, "jotTick")[4].clicked()
      compare(roomy.ticked, ["2025-11-29 09:05 peta"])
      // The count is fixed once the PRs have been seen: more of them later do not move the field of the note.
      roomy.openPrs = [{ url: "https://github.com/org/repo/pull/1", text: "PR 1", kind: "prdone", draft: false }]
      wait(50)
      var fixed = tall.notesShown
      roomy.openPrs = roomy.openPrs.concat([{ url: "https://github.com/org/repo/pull/2", text: "PR 2", kind: "pr", draft: false }])
      wait(50)
      compare(tall.notesShown, fixed)
      tall.destroy(); roomy.destroy()
      compare(view.jotWhen("2025-12-13 22:40"), "danas 22:40")
      compare(view.jotWhen("2025-12-12 18:10"), "jučer 18:10")
      compare(view.jotWhen("2025-12-01 09:05"), "1.12. 09:05")
      compare(view.jotWhen("x"), "")
      findAllByName(view, "jotTick")[1].clicked()
      compare(otok.ticked, ["2025-12-12 18:10 pitati Karla"])
      // A click on the field takes the keyboard; Enter keeps the note and empties the field.
      var input = findByName(view, "jotInput")
      verify(!input.mine)
      otok.startJot()
      verify(input.mine)
      input.text = "nova ideja"
      view.keep(input.text)
      compare(otok.jotted, ["nova ideja"])
      compare(input.text, "")
      view.keep("   ")
      compare(otok.jotted, ["nova ideja"])  // nothing to keep
      view.destroy(); otok.destroy()
      // The real island keeps the keyboard for the note while questions change, and a demo note is first.
      var svc = loadRealService()
      svc.demo = true
      svc.startJot()
      compare(svc.typingKey, "jot")
      svc.applyWait()
      compare(svc.typingKey, "jot")
      svc.jot("  prva  ")
      svc.jot("")
      compare(svc.jots.length, 1)
      compare(svc.jots[0].text, "prva")
      svc.tick(svc.jots[0])
      compare(svc.jots.length, 0)
      // Two the same in one minute: a check takes only the one.
      svc.jots = [{ id: "x", text: "isto" }, { id: "x", text: "isto" }]
      svc.tick(svc.jots[1])
      compare(svc.jots.length, 1)
      svc.destroy()
      wait(0)
    }

    // Damir 15.12.2026.: naslov u „Danas gotovo” ne puca u dva retka. Od 1.70.0 su oba stupca jednako široka (470, najviše 520
    // kad to traži pitanje agenta), pa dug naslov više ne širi desni stupac: ostaje u jednom retku s „…”.
    function test_23_both_columns_are_470_and_a_long_title_stays_in_one_row() {
      var sizes = function(title) {
        var otok = mockOtokComp.createObject(root, {
          limits: makeLimits(),
          doneToday: [{ at: 1765640000000, name: "Agent", text: title, ms: 120000 }]
        })
        var view = overviewComp.createObject(root, { otok: otok, rows: makeWorkRows(3) })
        wait(20)
        var out = { facts: view.factsWidth, left: view.leftWidth, row: findByName(view, "entryText").lineCount }
        view.destroy(); otok.destroy()
        return out
      }
      ;["Kratki", "x".repeat(50), "x".repeat(200)].forEach(function(title) {
        var r = sizes(title)
        compare(r.facts, 470, "desni stupac 470")
        compare(r.left, 470, "lijevi stupac 470")
        compare(r.row, 1, "naslov u jednom retku")
      })
    }

    function shownTexts(item, out) {
      if (item.visible && item.font !== undefined && item.text !== undefined && item.width > 0) out.push(String(item.text))
      for (var k = 0; k < item.children.length; k++) shownTexts(item.children[k], out)
      return out
    }

    // Damir 17.12.2026.: trajanja i ukupni brojevi ne pišu se u pregledu; trajanje je u oblačiću (test_31).
    function test_32_no_durations_and_no_totals() {
      var jobs = jobsOf([3, 1, 1, 1, 1, 1, 1])
      var otok = mockOtokComp.createObject(root, { limits: makeLimits(), openPrs: makePrs(), doneToday: jobs })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)
      view.jobOpen = view.jobId(jobs[0])  // its steps too
      wait(20)
      var ends = []
      findAllByName(view, "doneJob").forEach(function(row) {
        shownTexts(row, []).forEach(function(t) { if (/^\d+ (s|min|h|d)\b/.test(t)) ends.push(t) })
      })
      compare(ends.join(), "", "nijedan redak ne piše trajanje")
      ;["Danas", "Otvoreni PR-ovi"].forEach(function(name) {
        var head = findAllByName(view, "headSign").map(function(h) { return h.parent }).filter(function(h) { return h.text === name })[0]
        verify(head, name)
        compare(String(head.end), "", name + " bez ukupnog broja")
      })
      verify(findAllByName(view, "entryCount").some(function(c) { return c.visible }), "broj koraka ostaje")
      view.destroy(); otok.destroy()
    }

    // Damir 15.12.2026.: naslovi odjeljaka su samo ikona u boji (riječ je u oblačiću na miš i za čitač), a „inbox.md” je maknut.
    function test_24_part_heads_are_signs_without_words() {
      var otok = mockOtokComp.createObject(root, {
        limits: makeLimits(),
        openPrs: makePrs(),
        doneToday: [{ at: 1765640000000, name: "Doktor", text: "Zadatak", ms: 120000 }],
        notes: { history: [1], clear: function() {}, groups: [{ key: "a", sum: false, notes: [{ app: "Claude", summary: "Gotovo", body: "", at: 1765640000000, icon: "" }] }] }
      })
      var view = overviewComp.createObject(root, { otok: otok, rows: makeWorkRows(1) })
      wait(50)
      // 1.69.0: "Radi sada", "Danas gotovo" and "Obavijesti" are one part, the line of the day, called "Danas"
      var words = ["Danas", "Zapiši", "Otvoreni PR-ovi", "Limiti"]
      var heads = findAllByName(view, "headSign").map(function(h) { return h.parent })
      var named = heads.map(function(h) { return h.text }).filter(function(t) { return t !== "" })
      for (var i = 0; i < words.length; i++) verify(named.indexOf(words[i]) >= 0, words[i] + " ima naslov sa znakom")
      var out = shownTexts(view, [])
      for (i = 0; i < words.length; i++) verify(out.indexOf(words[i]) < 0, words[i] + " se ne piše kao tekst naslova")
      ;["Radi sada", "Danas gotovo", "Obavijesti", "Miruje"].forEach(function(w) { verify(named.indexOf(w) < 0, w + " više nije dio") })
      verify(out.indexOf("inbox.md") < 0, "inbox.md je maknut")
      // Orbovi i Runner nemaju znak, pa im riječ ostaje.
      otok.ampRunner = [{ key: "r", text: "Nit", chat: "T-1" }]
      otok.ampOrbs = [{ key: "o", text: "Nit", chat: "T-2" }]
      wait(50)
      out = shownTexts(view, [])
      verify(out.indexOf("Orbovi") >= 0 && out.indexOf("Runner") >= 0, "Orbovi i Runner zadržavaju tekst")
      heads.forEach(function(h) { if (h.signOnly) verify(h.tint != view.soft, h.text + " ima svoju boju") })
      // Riječ se kaže na miš: oblačić uz znak Limiti.
      var limitSign = heads.filter(function(h) { return h.text === "Limiti" })[0].children[0]
      var tip = findByName(limitSign, "headTip")
      compare(tip.opacity, 0)
      var at = limitSign.mapToItem(root, limitSign.width / 2, limitSign.height / 2)
      mouseMove(root, at.x, at.y)
      wait(30)
      mouseMove(root, at.x + 1, at.y)
      tryCompare(tip, "opacity", 1)
      compare(tip.text, "Limiti")
      view.destroy(); otok.destroy()
    }

    function test_21_a_new_face_waits_for_its_drop() {
      // Damir, 14.12.2026.: who starts shows in the capsule only after its drop went back into it.
      var svc = loadRealService()
      svc.demo = true
      verify(!svc.startComing)
      svc.dropKind = "start"; svc.dropping = true
      verify(svc.startComing)
      svc.dropKind = "done"
      verify(!svc.startComing)  // only a start waits
      svc.dropping = false
      svc.pending = { start: { jobs: [], at: Date.now() } }
      verify(svc.startComing)  // gathered, its drop not out yet
      svc.shown = { k: "note", jobs: [] }
      verify(!svc.startComing)  // a card is open: no drop now, the face comes at once
      svc.shown = null
      svc.hushed = true
      verify(!svc.startComing)  // Ne ometaj: no drop, nothing to wait for
      svc.destroy()
      wait(0)
    }

    function test_16_minimal_limits_two_accounts_and_mode_toggle() {
      var otok = mockOtokComp.createObject(root, {
        limits: [
          { provider: "claude", accountId: "main", account: "Max", accountFull: "Claude Max", plan: "Max 5x", active: true, primary: true, paused: false, group: "Claude", short: "5h", rowLabel: "5 h", pct: 0, stale: false, blocked: true, blockedUntil: "21:00" },
          { provider: "claude", accountId: "main", account: "Max", accountFull: "Claude Max", plan: "Max 5x", active: true, primary: true, paused: false, group: "Claude", short: "tj", rowLabel: "Tj.", pct: 100, stale: false, resets: "21:00" },
          { provider: "claude", accountId: "main", account: "Max", accountFull: "Claude Max", plan: "Max 5x", active: true, primary: true, paused: false, group: "Claude Fable", short: "tj", rowLabel: "Fable", pct: 56, stale: false, resets: "21:00" },
          { provider: "claude", accountId: "claude-drugi", account: "Pro", accountFull: "Claude Pro", plan: "Pro", active: false, primary: false, paused: true, statusText: "pauzirano", group: "Claude", short: "5h", rowLabel: "5 h", pct: 0, stale: true },
          { provider: "claude", accountId: "claude-drugi", account: "Pro", accountFull: "Claude Pro", plan: "Pro", active: false, primary: false, paused: true, statusText: "pauzirano", group: "Claude", short: "tj", rowLabel: "Tj.", pct: 0, stale: true },
          { provider: "agy", accountId: "", account: "", active: true, group: "Gemini", short: "5h", rowLabel: "5 h", pct: 44, stale: false, resets: "15:13" }
        ]
      })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)

      // 1.69.0: rings in one row, a group for each account: Claude Max (3 rings), Claude Pro (paused, 2 muted rings) and
      // Gemini (it fits in the same row, so it has no "+N" row)
      var groups = findAllByName(view, "ringGroup")
      compare(groups.length, 3)
      var names = findAllByName(view, "accountName")
      compare(names.map(function(n) { return n.text }), ["Claude Max", "Claude Pro", "Gemini"])
      verify(view.othersInline)
      verify(!findByName(view, "moreLimitsRow").visible)
      var pausedIcons = findAllByName(view, "accountPausedIcon")
      compare(pausedIcons.filter(function(p) { return p.visible }).length, 1, "samo Pro je pauziran")

      // Max: 5 h is blocked/muted, Tj. is locked red (0 % left), Fable is 44 % left
      var rings = findAllByName(groups[0], "limitRing")
      compare(rings.length, 3)
      verify(rings[0].blocked && rings[0].muted)
      verify(rings[1].locked)
      verify(findByName(rings[1], "limitLock").visible)
      compare(rings[1].shown, 0)
      compare(rings[2].shown, 44)
      verify(!rings[2].locked)
      var pro = findAllByName(groups[1], "limitRing")
      compare(pro.length, 2)
      verify(pro.every(function(r) { return r.muted && r.tipText === "Pauzirano" }))
      // The inline Gemini ring shows 56 % left in Ostalo mode
      var gemini = findAllByName(groups[2], "limitRing")[0]
      compare(gemini.shown, 56)

      // Click round swap toggle button -> switches to Potrošeno mode, rotates 180°, keeps urgent color on locked Tj.
      var toggle = findByName(view, "limitsModeToggle")
      var swapIcon = findByName(view, "limitsSwapIcon")
      verify(toggle && swapIcon)
      compare(toggle.tip, "Prikaz: ostalo")
      compare(swapIcon.rotation, 0)
      mouseClick(toggle, toggle.width / 2, toggle.height / 2)
      wait(20)
      verify(otok.limitsUsed)
      compare(toggle.tip, "Prikaz: potrošeno")
      compare(rings[1].shown, 100)
      compare(rings[2].shown, 56)
      compare(gemini.shown, 44)
      // Color stays urgent because actual remaining is 0 %
      verify(rings[1].locked)
      compare(String(findByName(rings[1], "limitLock").color), String(otok.ink(Commons.Color.urgent)))

      // Real Service.qml limitsMode + toggleLimitsMode
      var svc = loadRealService()
      svc.demo = true
      compare(svc.limitsMode, "left")
      compare(svc.limitShown({ pct: 80 }), 20)
      compare(svc.toggleLimitsMode(), "used")
      verify(svc.limitsUsed)
      compare(svc.limitShown({ pct: 80 }), 80)
      compare(String(svc.limitTint(svc.limitLeft({ pct: 80 }))), String(Commons.Color.warning))
      compare(String(svc.limitTint(svc.limitLeft({ pct: 100 }))), String(Commons.Color.urgent))
      svc.destroy()

      view.destroy()
      wait(0)
      otok.destroy()
    }

    // 1.69.0: the done jobs are rows of the line of the day: 8 rows in view (at least 5 of them events), the rest under the wheel.
    function test_17_done_icons_and_expand_and_pr_repo_and_expand() {
      var done = []
      for (var i = 0; i < 11; i++) {
        done.push({ at: 1765640000000 - i * 60000, app: i % 2 === 0 ? "orca" : "claude", name: "Agent", text: "Posao " + i, ms: 120000 })
      }
      var prs = [
        { url: "https://github.com/damir/omarchy-otok/pull/1", repo: "omarchy-otok", text: "PR 1", kind: "prdone", draft: false },
        { url: "https://github.com/damir/horvind-admin/pull/2", repo: "horvind-admin", text: "PR 2", kind: "prwait", draft: false },
        { url: "https://github.com/damir/omarchy/pull/3", repo: "omarchy", text: "PR 3", kind: "prfail", draft: false },
        { url: "https://github.com/damir/extra-repo/pull/4", text: "PR 4", kind: "pr", draft: true }
      ]
      var otok = mockOtokComp.createObject(root, { doneToday: done, openPrs: prs, limits: makeLimits() })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)

      // Done today: 8 rows in view, the rest under the wheel, no "Još" row; the card does not grow with the list.
      var doneList = findByName(view, "timelineList")
      verify(doneList)
      verify(!findByName(view, "moreDoneRow"))
      compare(doneList.rows, 8)
      verify(doneList.contentHeight > doneList.height)  // more under the wheel
      verify(doneList.most > 0)
      verify(doneList.layer.enabled)  // the bottom fades while there is more
      var track = findAllByName(doneList, "listTrack")[0], thumb = findAllByName(doneList, "listThumb")[0]
      verify(track.visible)  // and a thin track says how much more
      verify(thumb.height < track.height)
      compare(thumb.y, 0)
      var icons = findAllByName(doneList, "entryIcon")
      compare(icons.length, 11)
      verify(icons[0].visible && icons[0].width === Style.space(20), "1.69.0: znak na crti je 20, ne 16")
      // The wheel scrolls the list in its place, down to its end and no further.
      mouseWheel(doneList, doneList.width / 2, doneList.height / 2, 0, -120)
      wait(10)
      verify(doneList.contentY > 0)
      for (var w = 0; w < 10; w++) mouseWheel(doneList, doneList.width / 2, doneList.height / 2, 0, -120)
      wait(10)
      compare(doneList.contentY, doneList.most)
      verify(!doneList.layer.enabled)  // at the end nothing fades
      compare(thumb.y + thumb.height, track.height)  // and the thumb is at the bottom of its track
      // The wheel's area lies over the rows, but a click still opens the row under it.
      verify(findByName(doneList, "listWheel").acceptedButtons === Qt.NoButton)
      doneList.contentY = 0
      mouseClick(doneList, doneList.width / 2, Style.space(10))
      compare(otok.openedJobs.length, 1)

      // PRs: with 4 of them nothing scrolls and there is no track.
      var prsPart = findByName(view, "prsPart")
      var prsList = findByName(prsPart, "prsList")
      verify(prsList)
      compare(prsList.height, prsList.contentHeight)
      verify(!findAllByName(prsList, "listTrack")[0].visible)
      var tags = findAllByName(prsPart, "entryTag")
      compare(tags.length, 4)  // all four in view; the 4th takes its repo from the address
      verify(tags[0].visible)
      // Twelve PRs: as many in view as were counted when it opened (at least five), the rest under the wheel, no "Još" row.
      var twelve = []
      for (var k = 0; k < 12; k++) twelve.push({ url: "https://github.com/damir/r/pull/" + (k + 1), repo: "r", text: "PR " + k, kind: "pr" })
      otok.openPrs = twelve
      wait(20)
      verify(!findByName(prsPart, "morePrsRow"))
      verify(view.prShown >= 5)
      compare(prsList.rows, view.prShown)
      verify(prsList.contentHeight > prsList.height)
      verify(findAllByName(prsList, "listTrack")[0].visible)

      // Someone else's: the tag is who wrote it, the repo is in the bubble, and its failed check is not Damir's to fix.
      otok.openPrs = [
        { url: "https://github.com/org/r/pull/8", repo: "r", text: "Tuđi", kind: "prfail", author: "karlocicko" },
        { url: "https://github.com/org/r/pull/9", repo: "r", text: "Moj", kind: "prfail", author: "" }
      ]
      wait(20)
      var mixed = findAllByName(prsList, "entryTag").map(function(t) { return t.parent })
      compare(mixed.map(function(e) { return e.tag }), ["karlocicko", "r"])
      compare(mixed.map(function(e) { return e.tip }), ["r · provjere su pale", "Provjere su pale"])
      compare(mixed[0].endColor, view.soft)
      verify(!Qt.colorEqual(mixed[1].endColor, view.soft))

      view.destroy()
      wait(0)
      otok.destroy()
    }

    function test_17b_opening_the_overview_asks_github_now() {
      var svc = loadRealService(), news = null
      for (var i = 0; i < svc.data.length; i++) if (svc.data[i] && svc.data[i].command && String(svc.data[i].command).indexOf("news.py") >= 0) news = svc.data[i]
      verify(news !== null)
      news.writes = []
      svc.toggleAll("")
      compare(svc.shown.k, "all")
      compare(news.writes, ["poke\n"])
      svc.toggleAll("")  // closing it asks nothing
      compare(news.writes, ["poke\n"])
      svc.destroy()
    }

    function test_18_island_row_limit_gauge_and_limits_row_muted_alpha_and_prefs_race() {
      // 1) IslandRow limit notification ring follows limitShown in Ostalo and Potrošeno modes, tint stays by actual remaining
      var otok = mockOtokComp.createObject(root, { limitsMode: "left" })
      var limRow = islandRowComp.createObject(root, {
        otok: otok,
        kind: "limit",
        jobs: [{ key: "limit:claude:Weekly (7-day)", app: "news", kind: "limit", title: "Claude tjedni: ostalo 20 %", text: "Obnova u 21:00", pct: 80, critical: false }]
      })
      wait(20)
      var gauge = findByName(limRow, "rowGauge")
      verify(gauge && gauge.visible)
      compare(gauge.pct, 20)
      compare(String(gauge.tint), String(Commons.Color.warning))
      otok.toggleLimitsMode()
      wait(10)
      compare(gauge.pct, 80)
      compare(String(gauge.tint), String(Commons.Color.warning))
      limRow.destroy()
      wait(0)

      // 2) LimitsRow muted ring uses 0.28 alpha (never clamped to 0.9 by dim() in light theme)
      var lightOtok = mockOtokComp.createObject(root, {
        limits: [
          { provider: "claude", accountId: "main", account: "Max", accountFull: "Claude Max", active: true, primary: true, group: "Claude", short: "5h", rowLabel: "5 h", pct: 0, stale: false, blocked: true },
          { provider: "claude", accountId: "main", account: "Max", accountFull: "Claude Max", active: true, primary: true, group: "Claude", short: "tj", rowLabel: "Tj.", pct: 100, stale: false }
        ]
      })
      var lrow = limitsRowComp.createObject(root, { otok: lightOtok })
      wait(20)
      var rings = findAllByName(lrow, "limitRing")
      compare(rings.length, 2)
      verify(rings[0].muted)
      verify(Math.abs(rings[0].tone.a - 0.28) < 0.02, "Očekivan alpha ~0.28 za prigušeni prsten, dobiveno: " + rings[0].tone.a)
      lrow.destroy()
      lightOtok.destroy()
      otok.destroy()
      wait(0)

      // 3) Service.qml prefsReady / limitsModeTouched guard prevents race overwriting saved or newly toggled mode
      var svc = loadRealService()
      svc.demo = false
      verify(!svc.prefsReady && !svc.limitsModeTouched)
      // Simulate news.started before prefsFile finishes loading -> must NOT overwrite news.py with default "left"
      var newsProc = null, prefsFile = null
      for (var i = 0; i < svc.data.length; i++) {
        var obj = svc.data[i]
        if (obj && obj.path && String(obj.path).endsWith("/prefs.json")) prefsFile = obj
        if (obj && obj.command && String(obj.command).indexOf("news.py") >= 0) newsProc = obj
      }
      verify(prefsFile !== null && newsProc !== null)
      verify(prefsFile.atomicWrites === true)
      newsProc.writes = []
      newsProc.started()
      compare(newsProc.writes.length, 0)
      // Saved "used" loads -> limitsMode becomes "used" and sends "mode used\n"
      prefsFile._content = '{"limitsMode":"used"}'
      prefsFile.loaded()
      verify(svc.prefsReady)
      compare(svc.limitsMode, "used")
      verify(newsProc.writes.indexOf("mode used\n") >= 0)
      // If user toggles before another loaded() event, loaded() must NOT overwrite user's choice
      svc.toggleLimitsMode()
      verify(svc.limitsModeTouched)
      compare(svc.limitsMode, "left")
      prefsFile._content = '{"limitsMode":"used"}'
      prefsFile.loaded()
      compare(svc.limitsMode, "left")
      svc.destroy()
      wait(0)
    }

    // Otok 1.60.0: "Danas gotovo" je popis poslova; klik na posao s koracima otvara korake, kartica ne raste.
    function jobsOf(counts) {
      return counts.map(function(n, i) {
        var steps = []
        for (var k = 0; k < n; k++) steps.push({ key: "k" + i + "_" + k, at: 1765640000000 - i * 3600000 - k * 60000, app: "orca", name: "Doktor", text: "Korak " + i + "/" + k, ms: 30000 })
        return { id: "mark:p" + i, key: steps[0].key, at: steps[0].at, app: "orca", name: "Doktor", text: "Posao " + i, ms: 30000 * n, steps: steps }
      })
    }
    function test_28_done_jobs_open_their_steps_and_the_card_does_not_grow() {
      var otok = mockOtokComp.createObject(root, { doneToday: jobsOf([12, 1, 3, 1, 1, 1, 2, 1, 1, 1]) })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)
      var list = findByName(view, "timelineList")
      var jobs = findAllByName(list, "doneJob")
      compare(jobs.length, 10)
      var closed = list.height
      var eight = 0
      for (var i = 0; i < 8; i++) eight += jobs[i].baseHeight
      compare(closed, eight, "8 redaka poslova (1.69.0: bilo 5)")
      compare(findAllByName(list, "entryCount").filter(function(c) { return c.visible }).length, 3, "broj koraka samo od 2")
      verify(!findByName(list, "doneSteps").visible)
      // One step: opens the chat, as before.
      mouseClick(jobs[1], jobs[1].width / 2, jobs[1].baseHeight / 2)
      compare(otok.openedJobs.length, 1)
      compare(otok.openedJobs[0].key, "k1_0")
      // Many steps: open under the job, the list stays as tall, the rest is under the wheel.
      mouseClick(jobs[0], jobs[0].width / 2, jobs[0].baseHeight / 2)
      verify(jobs[0].open)
      compare(findAllByName(jobs[0], "doneSteps")[0].visible, true)
      compare(list.height, closed, "visina ostaje")
      verify(list.contentHeight > list.height)
      wait(30)
      compare(list.contentY, 0, "otvoreni je već na vrhu")
      // The open one goes to the top of the list when it is not there; the other one closes.
      list.contentY = jobs[2].y - jobs[2].baseHeight  // Damir scrolls to it with the wheel
      mouseClick(jobs[2], jobs[2].width / 2, jobs[2].baseHeight / 2)
      verify(jobs[2].open && !jobs[0].open, "najviše jedan otvoren")
      wait(30)
      compare(list.height, closed)
      compare(list.contentY, Math.min(list.most, jobs[2].y), "otvoreni posao je na vrhu liste")
      verify(list.contentY > 0)
      // A click on a step opens it.
      var stepRow = findAllByName(findAllByName(jobs[2], "doneSteps")[0], "entryText").map(function(t) { return t.parent })[0]
      mouseClick(stepRow, stepRow.width / 2, stepRow.height / 2)
      compare(otok.openedJobs.length, 2)
      compare(otok.openedJobs[1].key, "k2_0")
      // A new reading keeps it open (same id); when the job is gone it closes.
      var again = jobsOf([12, 1, 3, 1, 1, 1, 2, 1, 1, 1])
      otok.doneToday = again
      wait(30)
      compare(findAllByName(list, "doneJob").filter(function(j) { return j.open }).length, 1)
      verify(findAllByName(list, "doneJob")[2].open)
      otok.doneToday = again.filter(function(j) { return j.id !== "mark:p2" })
      wait(30)
      compare(view.jobOpen, "")
      view.destroy(); otok.destroy()
    }

    function test_29_few_jobs_may_grow_to_five_rows_when_one_is_open() {
      var otok = mockOtokComp.createObject(root, { doneToday: jobsOf([20, 1]) })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)
      var list = findByName(view, "timelineList")
      var jobs = findAllByName(list, "doneJob")
      var closed = list.height
      compare(closed, jobs[0].baseHeight + jobs[1].baseHeight)
      mouseClick(jobs[0], jobs[0].width / 2, jobs[0].baseHeight / 2)
      wait(20)
      verify(list.height > closed, "inače se koraci ne vide")
      compare(list.height, 5 * jobs[0].baseHeight, "najviše 5 redaka")
      // Three jobs or more: the list does not grow.
      otok.doneToday = jobsOf([20, 1, 1])
      wait(20)
      compare(list.height, findAllByName(list, "doneJob").reduce(function(h, j) { return h + j.baseHeight }, 0))
      view.destroy(); otok.destroy()
    }

    function test_30_demo_done_without_steps_is_one_step() {
      var otok = mockOtokComp.createObject(root, { doneToday: [{ at: 1765640000000, name: "Doktor", text: "Zadatak", ms: 120000 }] })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)
      var list = findByName(view, "timelineList")
      compare(findAllByName(list, "doneJob").length, 1)
      verify(!findAllByName(list, "entryCount")[0].visible)
      mouseClick(list, list.width / 2, Style.space(10))
      compare(otok.openedJobs.length, 1)
      view.destroy(); otok.destroy()
    }

    // Otok 1.60.0: zadnji odgovor posla ili koraka je oblačić na miš, nacrtan na razini pregleda (lista reže svoj sadržaj).
    function test_31_done_row_says_its_last_reply_in_a_bubble_outside_the_list() {
      var jobs = jobsOf([3, 1, 1, 1, 1, 1, 1, 1])
      jobs[0].said = "Zadnji odgovor posla. ".repeat(12)
      jobs[0].steps[1].said = "Odgovor koraka"
      jobs[1].said = ""
      var otok = mockOtokComp.createObject(root, { doneToday: jobs })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)
      var list = findByName(view, "timelineList")
      var rows = findAllByName(list, "doneJob")
      var tip = findByName(view, "rowTip")
      verify(tip && !tip.visible, "bez miša nema oblačića")
      var y0 = rows[0].y
      mouseMove(rows[0], rows[0].width / 2, 10)
      mouseMove(rows[0], rows[0].width / 2 + 2, 11)
      wait(250)
      verify(tip.visible && tip.opacity === 1)
      compare(tip.text, otok.duration(jobs[0].ms) + " · " + jobs[0].said)
      // (Item.contains() takes a point, not an item: it was "false" only because the bubble stood outside the list's box by luck.)
      var inList = false
      for (var up = tip.parent; up; up = up.parent) if (up === list) inList = true
      verify(!inList && tip.parent === view, "izvan liste")
      var p = tip.mapToItem(view, 0, 0)
      verify(p.x >= 0 && p.y >= 0 && p.x + tip.width <= view.width && p.y + tip.height <= view.height, "unutar kartice")
      verify(tip.width <= Style.space(280))
      verify(tip.lines > 1 && tip.height > Style.space(24), "više redaka")
      compare(rows[0].y, y0, "ništa se ne pomiče")
      // On a row without a reply the bubble says only how long it took.
      mouseMove(rows[1], rows[1].width / 2, 10)
      mouseMove(rows[1], rows[1].width / 2 + 2, 11)
      wait(250)
      verify(tip.visible)
      compare(tip.text, otok.duration(jobs[1].ms))
      // A step has its own.
      mouseClick(rows[0], rows[0].width / 2, 10)
      wait(30)
      var step = findAllByName(findAllByName(rows[0], "doneSteps")[0], "entryText").map(function(t) { return t.parent })[1]
      mouseMove(step, step.width / 2, 5)
      mouseMove(step, step.width / 2 + 2, 6)
      wait(250)
      compare(tip.text, otok.duration(jobs[0].steps[1].ms) + " · Odgovor koraka")
      verify(tip.visible)
      // The mouse leaves: it goes. A scroll takes it too, and it comes back only when the mouse moves.
      mouseMove(view, view.width - 2, view.height - 2)
      wait(250)
      verify(!tip.visible)
      mouseMove(step, step.width / 2, 5)
      mouseMove(step, step.width / 2 + 2, 6)
      wait(250)
      verify(tip.visible)
      mouseWheel(list, list.width / 2, list.height / 2, 0, -120)
      wait(250)
      verify(!tip.visible, "skrol ga makne")
      list.contentY = 0
      wait(30)
      mouseMove(step, step.width / 2, 7)
      wait(250)
      verify(tip.visible, "miš se pomakne: opet je tu")
      // A row that goes takes it.
      otok.doneToday = []
      wait(250)
      verify(!tip.visible)
      view.destroy(); otok.destroy()
    }
  }
}
