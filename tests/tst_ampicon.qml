import QtQuick
import QtTest
import "../src/AmpIcon.js" as AmpIcon
import "ampicon_expected.js" as Expected

// The icon Amp draws for a thread: shape, tilt and colour out of its id alone (AmpIcon.js).
TestCase {
  name: "AmpIcon"

  function numbers(path) { return path.split(/[ML ]/).filter(function(x) { return x !== "" }).map(Number) }
  function same(got, want, what) {
    compare(got.length, want.length, what)
    for (var i = 0; i < want.length; i++) {
      var a = numbers(got[i].path), b = numbers(want[i][0])
      compare(a.length, b.length, what + " line " + i)
      for (var k = 0; k < b.length; k++) verify(Math.abs(a[k] - b[k]) < 0.00005, what + " line " + i + ": " + a[k] + " != " + b[k])
      verify(Math.abs(got[i].opacity - want[i][1]) < 0.0002, what + " opacity " + i)
    }
  }

  function test_lines_are_amps() {
    for (var id in Expected.data)
      for (var shape of ["orb", "cube"]) {
        same(AmpIcon.lines(id, shape, 0), Expected.data[id][shape].rest, id + " " + shape)
        same(AmpIcon.lines(id, shape, 1), Expected.data[id][shape].turned, id + " " + shape + " turned")
      }
  }

  function test_colour_is_amps() {
    for (var id in Expected.data)
      for (var theme of ["dark", "light"]) {
        var got = Qt.color(AmpIcon.colour(id, theme === "light")), want = Expected.data[id][theme]
        var rgb = [got.r, got.g, got.b]
        for (var i = 0; i < 3; i++) verify(Math.abs(rgb[i] * 255 - want[i]) <= 2, id + " " + theme + ": " + got + " != " + want)
      }
  }

  // With no thread at work (the heads of the overview) the orb stands as in Dizajner's picture.
  function test_orb_without_a_thread() {
    var got = AmpIcon.lines("", "orb", 0)
    compare(got.length, 16)
    compare(got[0].path, "M6.69506 16.70418L7.77625 14.8495L9.06244 12.96839L10.49233 11.11948L12.02438 9.34655L13.6237 7.6956")
    compare(got[0].opacity, 0.1956)
    // The cube is the same for every thread.
    compare(AmpIcon.lines("", "cube", 0).length, 12)
  }
}
