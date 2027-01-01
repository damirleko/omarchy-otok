import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"

// One open PR as a card (1.75.0). Small (the number and the repository or author under the title) and the big one (the number, the tag,
// the title in up to four lines, the sign of the checks below) stand beside each other; the view of rows is PrRow (1.81.0).
// 1.76.0: the sign is the heaviest of what is the matter (checks failed, checks run, a conflict, comments not settled, checks passed),
// with its word ("2 komentara", "5 / 7", "spojeno") beside it, in the line under the title of a small card.
// Karlo's PR shows no comments, and its conflict is a gray sign without a word.
PrBase {
  id: pc
  cut: titleMeasure.truncated
  property bool tall: false  // 1.111.0: the small card under Linear's list: the title in two lines, the number under the sign, nothing else
  rowTip: tall  // it names no repository
  authorTip: tall && author !== "" && face === ""
  // Karlo's picture on a tall card stands after the number; with no room there before the title, in the bottom right corner, which the title leaves free.
  readonly property bool faceCorner: tall && face !== "" && Style.space(10) + pc.overview.boldNumberRoom + Style.space(3 + 14 + 2) > titleX
  readonly property real tallTop: (height - Style.space(20) - Style.space(2) - numberText.height) / 2  // of the sign with the number under it
  readonly property real titleX: big ? Style.space(12) : tall ? Math.max(Style.space(50), Style.space(10 + 4) + pc.overview.boldNumberRoom) : Style.space(41)
  readonly property real titleW: big ? width - Style.space(24) : width - titleX - Style.space(tall ? 8 : 11) - (faceCorner ? Style.space(16) : 0)
  // The motion of the big card, only for the card the overview played it for (Overview: playFx).
  readonly property bool fxOn: big && pc.overview.fxUrl === String(modelData.url)
  objectName: big ? "prBig" : tall ? "underPr" : "prCard"
  ink: big ? (red ? Theme.urgent : fxOn && mark === "conf" ? Qt.tint(pc.overview.signInk.prs, Util.alpha(Theme.urgent, pc.overview.fxHot)) : pc.overview.signInk.prs) : pc.overview.signInk.prs
  heat: !big ? 0 : fxOn && mark === "conf" ? pc.overview.fxHot : mark === "merged" ? 0.88 : 0
  // A new big card comes in, the merged one goes (a second after it says so). Never when the overview has only just opened.
  ParallelAnimation {
    id: enterAnim
    NumberAnimation { target: pc; property: "opacity"; from: 0; to: 1; duration: Style.duration(350); easing.type: Easing.OutCubic }
    NumberAnimation { target: pc; property: "scale"; from: 0.94; to: 1; duration: Style.duration(350); easing.type: Easing.OutCubic }
  }
  SequentialAnimation {
    id: leaveAnim
    PauseAnimation { duration: Style.duration(1000) }
    ParallelAnimation {
      NumberAnimation { target: pc; property: "opacity"; to: 0; duration: Style.duration(450); easing.type: Easing.OutCubic }
      NumberAnimation { target: pc; property: "slide"; to: -Style.space(60); duration: Style.duration(450); easing.type: Easing.OutCubic }
    }
  }
  NumberAnimation { id: wordIn; targets: [bigWord, smallWord]; property: "opacity"; from: 0; to: 1; duration: Style.duration(300); easing.type: Easing.OutCubic }
  onMarkChanged: {
    if (!big || !pc.overview.warm || Style.reduceMotion) return
    if (word) wordIn.restart()
    if (mark === "merged") leaveAnim.restart()
  }
  Component.onCompleted: if (big && pc.overview.warm && !Style.reduceMotion) enterAnim.start()
  CutMeasure { id: titleMeasure; of: titleText }
  Plain {  // the sign of the checks: small ones at the left in a field of 22, the big one below, from the left edge of the title
    objectName: "prSign"
    visible: !pc.ring
    x: pc.big ? Style.space(12) : Style.space(10)
    y: pc.big ? pc.height - height - Style.space(10) : pc.tall ? pc.tallTop + (Style.space(20) - height) / 2 : (pc.height - height) / 2
    width: Style.space(pc.big ? 24 : 22)
    horizontalAlignment: pc.big ? Text.AlignLeft : Text.AlignHCenter
    elide: Text.ElideNone
    font.pixelSize: Style.space(pc.big ? 22 : 18)
    color: pc.signInk
    text: pc.sign
    scale: pc.fxOn ? pc.overview.fxPop : 1
    transform: Translate { x: pc.fxOn ? Style.space(5) * Math.sin(pc.overview.fxShake * 23.8) * (1 - pc.overview.fxShake) : 0 }
  }
  PrRing {
    live: pc.overview.live
    objectName: "prRing"
    visible: pc.ring
    width: Style.space(pc.big ? 24 : 20)
    x: pc.big ? Style.space(12) : Style.space(10) + (Style.space(22) - width) / 2
    y: pc.big ? pc.height - height - Style.space(10) + Style.space(1) : pc.tall ? pc.tallTop : (pc.height - height) / 2
    line: Style.space(pc.big ? 3 : 2.5)
    tint: pc.signInk
    done: pc.done
    total: pc.total
  }
  Plain {  // the word of the big card, beside its sign
    id: bigWord
    objectName: "prWord"
    visible: pc.big && pc.word !== ""
    x: Style.space(12) + Style.space(30)
    y: pc.height - Style.space(10) - Style.space(22) / 2 - height / 2 - Style.space(3)
    width: pc.width - x - Style.space(12)
    font.pixelSize: Style.font.subtitle
    font.bold: true
    color: pc.signInk
    text: pc.word
  }
  Rectangle {  // the big card while checks run: a light line along the bottom (not with Style.reduceMotion)
    objectName: "prLine"
    visible: pc.big && pc.ring && !Style.reduceMotion
    x: Style.space(16); y: pc.height - Style.space(4)
    width: pc.width - Style.space(32); height: Style.space(3)
    color: "transparent"
    clip: true
    Rectangle {
      id: runner
      width: Style.space(100); height: parent.height; radius: Theme.radius(height / 2)
      gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: Util.alpha(pc.signInk, 0) }
        GradientStop { position: 0.5; color: pc.signInk }
        GradientStop { position: 1; color: Util.alpha(pc.signInk, 0) }
      }
      NumberAnimation on x { running: pc.big && pc.ring && !Style.reduceMotion && pc.overview.live; from: -runner.width; to: pc.width - Style.space(32); duration: 1800; loops: Animation.Infinite }
    }
  }
  Plain {
    id: numberText
    objectName: "prNumber"
    visible: pc.big || pc.tall
    x: Style.space(pc.tall ? 10 : 12)
    y: pc.tall ? pc.tallTop + Style.space(22) : Style.space(11)
    width: pc.tall ? pc.titleX - x - Style.space(4) : pc.width - Style.space(24) - Style.space(104)
    font.pixelSize: pc.tall ? Style.font.caption : Style.space(19)
    font.bold: true
    color: pc.tall ? pc.overview.soft : Commons.Color.popups.text
    text: pc.number
  }
  Tag { soft: pc.overview.soft;  // the author or the repository
    visible: pc.big
    width: pc.face !== "" ? Style.space(22) : natural
    height: Style.space(16)
    x: pc.width - Style.space(12) - width
    y: Style.space(11) + (Style.space(19) * 1.3 - height) / 2
    text: pc.face !== "" ? "" : pc.tag
    KarloFace {
      objectName: "prTagFace"
      visible: pc.face !== ""
      anchors.centerIn: parent
      size: Style.space(14)
      badge: false
      job: ({ avatar: pc.face })
    }
  }
  Plain {
    id: titleText
    objectName: "prTitle"
    x: pc.titleX
    y: pc.big ? Style.space(11) + Style.space(19) * 1.3 + Style.space(10) : (pc.height - height - (pc.tall ? 0 : underText.height)) / 2
    width: pc.titleW
    font.pixelSize: Style.font.body
    font.bold: pc.big
    wrapMode: pc.big || pc.tall ? Text.Wrap : Text.NoWrap
    // Four lines, fewer where the card is not high enough for them above the sign.
    maximumLineCount: pc.big ? Math.max(1, Math.min(4, Math.floor((pc.height - y - Style.space(36)) / Math.max(1, Math.ceil(pc.overview.bodyBold.height))))) : pc.tall ? 2 : 1
    text: pc.modelData.text || ""
  }
  Plain {  // under the title of a small card: the number and the tag (or the word, where there is one)
    id: underText
    objectName: "prUnder"
    visible: !pc.big && !pc.tall
    x: pc.titleX
    y: titleText.y + titleText.height
    width: pc.titleW
    font.pixelSize: Style.font.caption
    color: pc.overview.soft
    text: pc.face !== "" || pc.mark === "conf" && pc.word === "" && !pc.author ? pc.number : pc.number + " \u00B7 " + (pc.word !== "" ? "" : pc.tag)
  }
  TextMetrics { id: underHead; font: underText.font; text: pc.number + (pc.face !== "" ? " " : " \u00B7 ") }  // where the word or the picture begins
  KarloFace {
    id: smallFace
    objectName: "prFace"
    visible: !pc.big && pc.face !== ""
    x: !pc.tall ? underText.x + underHead.advanceWidth : pc.faceCorner ? pc.width - width - Style.space(6) : numberText.x + numberText.implicitWidth + Style.space(3)
    y: !pc.tall ? underText.y + (underText.height - height) / 2 : pc.faceCorner ? pc.height - height - Style.space(4) : numberText.y + (numberText.height - height) / 2
    size: Style.space(14)
    badge: false
    job: ({ avatar: pc.face })
  }
  Plain {
    id: smallWord
    objectName: "prWordSmall"
    visible: !pc.big && !pc.tall && pc.word !== ""
    readonly property real beside: pc.face !== "" ? smallFace.width + Style.space(5) : 0  // the picture, when there is one, stands before the word
    x: underText.x + underHead.advanceWidth + beside
    y: underText.y
    width: Math.max(0, pc.titleW - underHead.advanceWidth - beside)
    font.pixelSize: Style.font.caption
    font.bold: true
    color: pc.signInk
    text: pc.word
  }
}
