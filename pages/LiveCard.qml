import QtQuick
import ".."
import "../ui"

// A live entry of kind "card": opens once as a big card, like the weather
// card (title, the `lines` as label and value, the body, the buttons).
// It opens passive (no keyboard); closing it, a click away once it was
// clicked, or 30 s left alone answer "dismiss".
Item {
  id: liveCard
  property var root
  implicitWidth: root.u(380)
  implicitHeight: Math.ceil(cardScroll.height) + root.u(36)
  // called once the card is taken over: Esc closes it
  function takeFocus() { liveCard.root.keyCatcher.forceActiveFocus() }
  // a click on the card takes it over: keyboard, and a click away closes it
  MouseArea {
    anchors.fill: parent
    onClicked: liveCard.root.activateCard()
  }
  LiveScroll {
    id: cardScroll
    root: liveCard.root
    x: liveCard.root.u(20)
    y: liveCard.root.u(18)
    width: liveCard.width - liveCard.root.u(40)
    maxHeight: liveCard.root.liveMaxH
    fullHeight: cardView.implicitHeight
    LiveEntryView {
      id: cardView
      root: liveCard.root
      card: true
      width: cardScroll.width
      entry: liveCard.root.liveCardShown
    }
  }
}
