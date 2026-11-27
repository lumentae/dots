// IslandHit.qml: invisible input area with the same horizontal place and size
// as a bar island, measured from `origin` (the sliding content item) but not
// moving with the reveal slide. Bar.qml uses these for its input mask.
import QtQuick

Item {
    required property Item island
    required property Item origin

    x: origin.x + island.x + (island.parent === origin ? 0 : island.parent.x)
    width: island.width
    height: island.height
}
