import QtQuick
import QtTest
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/CheckProgress.js" as CP
import "izvor.js" as Izvor

// 1.126.0: the checks of a pull request in the pill. The sign of the PR fills up (dots and a little train are the other
// looks, prefs.json), green for a moment only when they passed, red when one failed.
Item {
  id: root
  width: 600
  height: 200

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function service() {
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
  }
  function find(item, name) {
    if (!item) return null
    if (item.objectName === name) return item
    var k = item.children || []
    for (var i = 0; i < k.length; i++) { var r = find(k[i], name); if (r) return r }
    return null
  }
  function seen(item) {  // the one mark that is seen: the line on its way out has a hidden one of its own
    if (!item) return null
    if (item.objectName === "checkMark" && item.visible) return item
    var k = item.children || []
    for (var i = 0; i < k.length; i++) { var r = seen(k[i]); if (r) return r }
    return null
  }
  function url(n) { return "https://github.com/damir/otok/pull/" + n }
  function row(kind, done, total, failed, n) { return { key: "pr:" + url(n || 7), url: url(n || 7), kind: kind, app: "news", text: "Gumb", since: Date.now() - 60000, done: done, total: total, failed: failed || 0 } }
  function open(kind, n) { return { key: "pr:" + url(n || 7), url: url(n || 7), kind: kind, text: "Gumb", done: 0, total: 0 } }

  PillSize { id: size; bar: 34 }
  PillFace { id: face; fit: size; y: 10; face: null }
  PillEnd { id: end; fit: size; y: 60; width: implicitWidth; face: null }
  CheckMark { id: mark; y: 120 }

  TestCase {
    name: "Provjere1126"
    when: windowShown
    property var s: null

    function init() { Style.reduceMotion = false; mark.visible = true; mark.live = true; mark.row = null; mark.look = "sign" }
    function cleanup() { if (s) s.destroy(); s = null; wait(10) }

    // ---- the one place of the numbers

    function test_01_progress() {
      var p = CP.progress(root.row("prwait", 2, 5))
      compare([p.state, p.done, p.total, p.failed, p.unknown], ["wait", 2, 5, 0, false])
      fuzzyCompare(p.share, 0.4, 0.001)
      compare(CP.progress(root.row("prwait", 0, 1)).unknown, true)
      compare(CP.progress(root.row("prwait", 0, 0)).unknown, true)
      compare(CP.progress({ kind: "prwait" }).unknown, true)
      compare(CP.progress(null).state, "wait")
      verify(CP.progress(root.row("prwait", 5, 5)).share < 1, "unfinished never looks done")
      compare(CP.progress(root.row("prfail", 3, 5, 0)).failed, 1, "a failed one is at least one")
      compare(CP.progress(root.row("prfail", 3, 5, 1)).state, "fail")
      compare(CP.progress(root.row("prdone", 0, 0)).share, 1)
    }
    function dots(kind, done, total, failed) { return CP.dots(CP.progress(root.row(kind, done, total, failed))).join(" ") }
    function test_02_dots() {
      compare(dots("prwait", 0, 0), "wait")
      compare(dots("prwait", 0, 1), "wait")
      compare(dots("prwait", 0, 3), "wait wait wait")
      compare(dots("prwait", 2, 5), "ok ok wait wait wait")
      compare(dots("prwait", 11, 12), "ok ok ok ok wait", "shortened in proportion")
      compare(dots("prwait", 12, 12), "ok ok ok ok wait", "not finished is never all green")
      compare(dots("prwait", 100, 101), "ok ok ok ok wait")
      compare(dots("prfail", 3, 5, 1), "ok ok fail wait wait")
      compare(dots("prfail", 40, 40, 1), "ok ok ok ok fail", "a failed one is always seen")
      compare(dots("prfail", 5, 40, 3), "fail wait wait wait wait")
      compare(dots("prfail", 2, 2, 2), "fail fail")
      compare(dots("prfail", 0, 0, 0), "fail")
      compare(dots("prdone", 0, 0), "ok")
      compare(dots("prdone", 3, 3), "ok ok ok")
      compare(dots("prdone", 12, 12), "ok ok ok ok ok")
    }

    // ---- the drawing

    function test_03_width_stays_while_the_data_changes() {
      for (var look of ["sign", "dots", "train"]) {
        mark.look = look
        mark.row = root.row("prwait", 0, 0)
        var w = mark.width
        verify(w > 0)
        for (var r of [root.row("prwait", 0, 1), root.row("prwait", 1, 3), root.row("prwait", 4, 12), root.row("prfail", 4, 12, 2), root.row("prdone", 12, 12), root.row("prwait", 0, 1), root.row("prwait", 0, 0)]) {
          mark.row = r
          compare(mark.width, w, look)
        }
      }
    }
    function test_04_moves_only_while_running_and_seen() {
      for (var look of ["sign", "dots", "train"]) {
        mark.look = look
        mark.row = root.row("prwait", 2, 5)
        var a = mark.phase
        tryVerify(function() { return mark.phase !== a }, 500, look)
        for (var stop of [function() { mark.live = false }, function() { mark.visible = false }, function() { Style.reduceMotion = true },
                          function() { mark.row = root.row("prfail", 2, 5, 1) }, function() { mark.row = root.row("prdone", 5, 5) }]) {
          mark.live = true; mark.visible = true; Style.reduceMotion = false; mark.row = root.row("prwait", 2, 5)
          stop()
          verify(!mark.moving, look)
        }
        mark.live = true; mark.visible = true; Style.reduceMotion = false
      }
    }
    function test_05_passing_hops_once_and_not_with_reduced_motion() {
      mark.row = root.row("prwait", 2, 5)
      mark.row = root.row("prdone", 5, 5)
      tryVerify(function() { return mark.scale > 1 }, 400)
      tryCompare(mark, "scale", 1, 1500)
      Style.reduceMotion = true
      mark.row = root.row("prwait", 2, 5)
      mark.row = root.row("prdone", 5, 5)
      wait(120)
      compare(mark.scale, 1)
    }
    function test_06_the_colors() {
      mark.row = root.row("prwait", 2, 5)
      var wait_ = String(mark.tone)
      mark.row = root.row("prfail", 2, 5, 1)
      var red = String(mark.tone)
      mark.row = root.row("prdone", 5, 5)
      var green = String(mark.tone)
      verify(wait_ !== red && red !== green && green !== wait_)
    }

    function test_06b_the_part_not_filled_is_grey_and_not_the_ground() {
      verify(!Qt.colorEqual(mark.dim, Commons.Color.background), String(mark.dim))
      verify(mark.dim.hslLightness > 0.3, String(mark.dim))
    }
    function test_02b_every_number_of_checks() {
      var bad = []
      for (var total = 1; total <= 30; total++) for (var done = 0; done <= total; done++) {
        for (var failed = 0; failed <= done; failed++) {
          var d = CP.dots(CP.progress(root.row("prfail", done, total, failed))), tag = [done, total, failed].join("/")
          if (d.length !== Math.min(5, total)) bad.push("length " + tag)
          if (d.indexOf("fail") < 0) bad.push("no red " + tag)
          if (done === total && d.indexOf("wait") >= 0) bad.push("wait " + tag + " " + d.join())
          // The only check there is, when it failed, has finished.
          if (done < total && total > 1 && d.indexOf("wait") < 0) bad.push("no wait " + tag + " " + d.join())
        }
        var w = CP.dots(CP.progress(root.row("prwait", done, total)))
        if (w.indexOf("wait") < 0 || w.indexOf("fail") >= 0) bad.push("running " + done + "/" + total + " " + w.join())
        if (CP.dots(CP.progress(root.row("prdone", done, total))).some(function(x) { return x !== "ok" })) bad.push("passed " + done + "/" + total)
      }
      compare(bad.slice(0, 8).join(" | "), "")
    }

    // ---- the pill

    function faceOf(line, ci, look) {
      return { line: line, second: null, idle: false, time: "", more: 0, rotates: false, rhythm: "work", rhythmTone: "white", ci: ci, look: look }
    }
    function test_07_the_pill_draws_the_chosen_look_left_and_right_of_the_clock() {
      for (var look of ["sign", "dots", "train"]) {
        for (var kind of ["prwait", "prfail", "prdone"]) {
          var r = root.row(kind, 2, 5, kind === "prfail" ? 1 : 0)
          face.face = faceOf({ id: r.key, job: r, icon: kind === "prfail" ? "failed" : "checks", name: "PR #7", text: "" }, r, look)
          wait(320)
          var l = root.seen(face)
          verify(l, kind + " " + look + " left")
          compare([l.look, l.checkState], [look, kind === "prfail" ? "fail" : kind === "prdone" ? "ok" : "wait"], kind)
          end.face = faceOf({ id: "x", job: null, icon: "face", name: "", text: "" }, r, look)
          var right = root.seen(end)
          verify(right, kind + " " + look + " right")
          compare(right.look, look)
        }
      }
      end.face = faceOf({ id: "x", job: null, icon: "face", name: "", text: "" }, null, "sign")
      verify(!root.seen(end))
    }

    // ---- what Service hands on

    function service() {
      s = root.service()
      s.demo = true
      s.passedMs = 250
      return s
    }
    // As news.py says it: `passed` names the ones it believes have passed.
    function news(prs, opened, passed) { s.takeNews({ events: [], prs: prs, passed: passed || [], open: opened || prs.map(function(p) { return root.open(p.kind, Number(p.url.split("/").pop())) }) }) }
    function shows() { var f = s.face; return f.line.job && String(f.line.job.url || "") ? f.line.job.kind + " " + f.line.job.url.split("/").pop() : f.idle ? "idle" : "?" }

    function test_08_green_for_a_moment_only_when_they_passed() {
      service()
      news([root.row("prwait", 2, 5)])
      compare(shows(), "prwait 7")
      compare(s.checkPr.done, 2)
      news([], [root.open("prdone")], [root.url(7)])
      compare(shows(), "prdone 7")
      compare(CP.progress(s.checkPr).state, "ok")
      compare(s.face.rhythm, "done")
      compare(s.face.ci, null, "the left side tells of them")
      tryVerify(function() { return s.face.idle }, 1500)
    }
    function test_09_no_green_without_a_pass() {
      service()
      // The list of the open ones alone says nothing: "prdone" after one reading, or with GitHub not answering since, is no pass.
      for (var after of [[root.open("prmerged")], [root.open("pr")], [], [root.open("prfail")], [root.open("prwait")], [root.open("prdone")]]) {
        news([root.row("prwait", 2, 5)])
        news([], after)
        verify(s.face.idle, JSON.stringify(after.map(function(o) { return o.kind })))
      }
    }
    function test_09b_only_one_the_pill_was_showing_turns_green() {
      service()
      news([], [root.open("prdone")], [root.url(7)])  // it went before (GitHub did not answer)
      verify(s.face.idle)
      news([root.row("prwait", 2, 5)])
      news([], [root.open("prdone", 99)], [root.url(99)])
      verify(s.face.idle)
    }
    function test_10_a_new_check_ends_the_green() {
      service()
      s.passedMs = 60000
      news([root.row("prwait", 2, 5)])
      news([], [root.open("prdone")], [root.url(7)])
      news([root.row("prwait", 0, 6)])
      compare(shows(), "prwait 7")
      news([], [root.open("pr")])
      verify(s.face.idle, "the green does not come back")
    }
    function test_11_none_one_more_and_back_while_the_pill_is_seen() {
      service()
      news([])
      verify(s.face.idle)
      news([root.row("prwait", 0, 1)])
      compare(shows(), "prwait 7")
      news([root.row("prwait", 1, 3), root.row("prwait", 0, 2, 0, 8)])
      compare([shows(), s.face.more, s.checkPr.total], ["prwait 7", 1, 3])
      // the first passes: green for a moment, the other one is in the number, then it takes the place
      news([root.row("prwait", 0, 2, 0, 8)], [root.open("prdone"), root.open("prwait", 8)], [root.url(7)])
      compare([shows(), s.face.more], ["prdone 7", 1])
      tryCompare(s, "passedPr", null, 1500)
      compare([shows(), s.face.more], ["prwait 8", 0])
      news([root.row("prwait", 0, 2, 0, 8), root.row("prwait", 0, 2, 0, 7)])
      news([])
      verify(s.face.idle)
    }
    function test_12_a_failed_one_is_before_the_green() {
      service()
      s.passedMs = 60000
      news([root.row("prwait", 1, 2, 0, 8), root.row("prwait", 2, 5)])
      news([root.row("prfail", 1, 2, 1, 8)], [root.open("prfail", 8), root.open("prdone")], [root.url(7)])
      compare(shows(), "prfail 8")
      compare(s.checkPr.failed, 1)
    }
    function test_13_beside_who_works() {
      service()
      s.passedMs = 60000
      s.take({ active: [{ key: "cc:1", app: "claude", name: "Claude", avatar: "", text: "Posao", said: "", since: Date.now() - 60000, pids: [] }], wait: [], events: [] })
      news([root.row("prwait", 2, 5)])
      compare([s.face.ci.kind, s.face.ci.done, s.face.look], ["prwait", 2, "sign"])
      news([], [root.open("prdone")], [root.url(7)])
      compare(s.face.ci.kind, "prdone")
      compare(s.face.ci.url, root.url(7))
    }
    function test_14_the_choice_is_kept() {
      service()
      s.demo = false
      compare(s.checkLook, "sign")
      s.prefsReady = true
      compare(s.setCheckLook("dots"), "dots")
      compare(JSON.parse(s.prefs.text()).checkLook, "dots")
      compare(s.face.look, "dots")
      compare(s.setCheckLook("rocket"), "sign")
      verify(!("checkLook" in JSON.parse(s.prefs.text())), "the default is left out")
      s.destroy()
      for (var read of [["train", "train"], ["dots", "dots"], ["sign", "sign"], ["x", "sign"], [undefined, "sign"]]) {
        service()
        s.checkLookTouched = false
        s.prefs.setText(JSON.stringify({ checkLook: read[0] }))
        s.prefs.loaded()
        compare(s.checkLook, read[1], String(read[0]))
        s.destroy()
      }
      service()
      s.demo = false
      s.setCheckLook("train")
      s.prefs.setText(JSON.stringify({ checkLook: "dots" }))
      s.prefs.loaded()
      compare(s.checkLook, "train", "a click before the file is read stays")
    }
  }
}
