import QtQuick
import QtQuick.Controls as QQC2

/*
 * ORBITAL DARK — circular icon button used for the power controls.
 * SPDX-License-Identifier: MIT
 */
Item {
    id: button

    property string iconSource: ""
    property string tip: ""
    signal clicked()

    implicitWidth: 40
    implicitHeight: 40
    // Disabled controls still have to be legible: 0.32 made them vanish over
    // the nebula. Test-mode also reports every capability as false, so this is
    // the state you see in a greeter screenshot rather than on a live seat.
    opacity: enabled ? 1.0 : 0.45
    activeFocusOnTab: true

    Rectangle {
        id: disc
        anchors.fill: parent
        radius: width / 2
        color: area.containsMouse ? Qt.rgba(0.65, 0.42, 1.0, 0.24)
                                  : Qt.rgba(0.031, 0.027, 0.051, 0.62)
        border.width: 1
        border.color: button.activeFocus ? "#E7D7FF"
                                      : Qt.rgba(1, 1, 1, 0.14)

        Behavior on color {
            ColorAnimation { duration: 140 }
        }
    }

    Image {
        anchors.centerIn: parent
        width: Math.round(parent.width * 0.50)
        height: width
        source: button.iconSource
        fillMode: Image.PreserveAspectFit
        opacity: 0.96
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }

    Keys.onReturnPressed: button.clicked()
    Keys.onEnterPressed: button.clicked()
    Keys.onSpacePressed: button.clicked()

    QQC2.ToolTip.visible: area.containsMouse && button.tip !== ""
    QQC2.ToolTip.text: button.tip
    QQC2.ToolTip.delay: 400
}
