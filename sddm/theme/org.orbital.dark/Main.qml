/*
 * ORBITAL DARK — SDDM greeter theme
 * SPDX-License-Identifier: MIT
 *
 * Self-contained: QtQuick + QtQuick.Controls only. No SddmComponents, no
 * Kirigami, no Plasma imports — so the theme keeps rendering if those
 * modules change between releases.
 *
 * SDDM injects: config, sddm, userModel, sessionModel, screenModel.
 * Layout is proportional to the primary screen's geometry, so 1080p, 1440p
 * and 4K all scale without a dpi setting.
 */

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

Rectangle {
    id: root

    width: 1920
    height: 1080
    color: "#08070D"

    // ---- palette --------------------------------------------------------
    readonly property color bg: "#08070D"
    readonly property color primary: "#A66BFF"
    readonly property color lavender: "#C8A8FF"
    readonly property color highlight: "#E7D7FF"
    readonly property color text: "#F5F0FF"
    readonly property color muted: "#A99BBF"
    readonly property color hairline: Qt.rgba(1, 1, 1, 0.10)
    readonly property color field: Qt.rgba(1, 1, 1, 0.035)
    readonly property color panel: Qt.rgba(0.031, 0.027, 0.051, 0.72)
    readonly property color primarySoft: Qt.rgba(0.65, 0.42, 1.0, 0.20)
    readonly property string fontFamily: "Ubuntu Sans"

    property date now: new Date()
    property string errorText: ""

    readonly property int hour: now.getHours()
    readonly property string greeting: {
        if (hour >= 5 && hour < 12)
            return "GOOD MORNING";
        if (hour >= 12 && hour < 17)
            return "GOOD AFTERNOON";
        return "GOOD EVENING";
    }

    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: root.now = new Date()
    }

    // ======================================================================
    // backdrop — one copy per physical screen
    // ======================================================================
    Repeater {
        model: screenModel

        delegate: Item {
            x: geometry.x
            y: geometry.y
            width: geometry.width
            height: geometry.height

            Image {
                anchors.fill: parent
                source: "background.png"
                fillMode: Image.PreserveAspectCrop
                asynchronous: false
                smooth: true
            }

            Image {
                anchors.fill: parent
                source: "stars-a.png"
                fillMode: Image.Stretch
                opacity: 0.40

                SequentialAnimation on opacity {
                    loops: Animation.Infinite
                    running: true
                    NumberAnimation {
                        from: 0.40; to: 0.74
                        duration: 3400
                        easing.type: Easing.InOutSine
                    }
                    NumberAnimation {
                        from: 0.74; to: 0.40
                        duration: 3400
                        easing.type: Easing.InOutSine
                    }
                }
            }

            Image {
                anchors.fill: parent
                source: "stars-b.png"
                fillMode: Image.Stretch
                opacity: 0.26

                SequentialAnimation on opacity {
                    loops: Animation.Infinite
                    running: true
                    NumberAnimation {
                        from: 0.26; to: 0.62
                        duration: 5100
                        easing.type: Easing.InOutSine
                    }
                    NumberAnimation {
                        from: 0.62; to: 0.26
                        duration: 5100
                        easing.type: Easing.InOutSine
                    }
                }
            }

            Image {
                anchors.fill: parent
                source: "scrim.png"
                fillMode: Image.Stretch
            }
        }
    }

    // ======================================================================
    // the interface, pinned to the primary screen's geometry
    // ======================================================================
    Item {
        id: ui

        property variant geometry: screenModel.geometry(screenModel.primary)

        x: geometry.x
        y: geometry.y
        width: geometry.width
        height: geometry.height

        readonly property real unit: Math.min(width, height)
        readonly property real emblemSize: Math.round(unit * 0.112)
        readonly property real cardWidth: Math.min(width * 0.40, unit * 0.58)
        readonly property real pad: Math.round(unit * 0.022)

        // ---- emblem ------------------------------------------------------
        Item {
            id: emblem
            width: ui.emblemSize
            height: width
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(parent.height * 0.052)

            Image {
                anchors.centerIn: parent
                width: Math.round(parent.width * 1.35)
                height: width
                source: "glow.png"
                opacity: 0.34
            }

            Image {
                anchors.fill: parent
                source: "emblem.png"
                fillMode: Image.PreserveAspectFit
                asynchronous: false
            }

            SequentialAnimation on opacity {
                loops: Animation.Infinite
                running: true
                NumberAnimation {
                    from: 0.90; to: 1.0
                    duration: 2600
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    from: 1.0; to: 0.90
                    duration: 2600
                    easing.type: Easing.InOutSine
                }
            }
        }

        // ---- identity ----------------------------------------------------
        Text {
            id: wordmark
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: emblem.bottom
            anchors.topMargin: Math.round(ui.unit * 0.012)
            text: "BEZALEEL"
            color: root.text
            renderType: Text.NativeRendering
            font.family: root.fontFamily
            font.pixelSize: Math.round(ui.unit * 0.043)
            font.weight: Font.Light
            font.letterSpacing: Math.round(ui.unit * 0.043 * 0.30)
            anchors.horizontalCenterOffset: -Math.round(font.letterSpacing / 2)
        }

        Text {
            id: greeting
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: wordmark.bottom
            anchors.topMargin: Math.round(ui.unit * 0.004)
            text: root.greeting
            color: root.lavender
            renderType: Text.NativeRendering
            font.family: root.fontFamily
            font.pixelSize: Math.round(ui.unit * 0.0125)
            font.letterSpacing: Math.round(ui.unit * 0.0125 * 0.34)
            anchors.horizontalCenterOffset: -Math.round(font.letterSpacing / 2)
        }

        // ---- login card --------------------------------------------------
        Rectangle {
            id: card
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: greeting.bottom
            anchors.topMargin: Math.round(ui.unit * 0.026)
            width: ui.cardWidth
            height: cardColumn.implicitHeight + ui.pad * 2
            radius: Math.round(ui.unit * 0.018)
            color: root.panel
            border.width: 1
            border.color: Qt.rgba(0.65, 0.42, 1.0, 0.22)

            ColumnLayout {
                id: cardColumn
                x: ui.pad
                y: ui.pad
                width: card.width - ui.pad * 2
                spacing: Math.round(ui.unit * 0.014)

                // ---- user + session ------------------------------------
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(ui.unit * 0.010)

                    ListView {
                        id: userList
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.round(ui.unit * 0.058)
                        orientation: ListView.Horizontal
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: userModel
                        currentIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
                        activeFocusOnTab: true
                        focus: false

                        delegate: Item {
                            id: userItem
                            width: userList.count > 1 ? Math.round(ui.unit * 0.20) : userList.width
                            height: userList.height

                            readonly property string userName: model.name
                            readonly property string userReal: model.realName || model.name
                            readonly property bool needsPassword: model.needsPassword === true

                            // A packaged face icon is used when the user actually
                            // has one; the stock silhouette never is (it is black
                            // on transparent and disappears on this card).
                            readonly property string faceUrl: {
                                if (!model.icon || model.icon.length === 0)
                                    return "";
                                if (model.icon.indexOf("/usr/share/sddm/faces/") >= 0)
                                    return "";
                                return model.icon.indexOf("file://") === 0
                                        ? model.icon : "file://" + model.icon;
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: Math.round(ui.unit * 0.010)
                                visible: userList.count > 1
                                color: userList.currentIndex === index
                                       ? Qt.rgba(0.65, 0.42, 1.0, 0.10) : "transparent"
                                border.width: userList.currentIndex === index ? 1 : 0
                                border.color: Qt.rgba(0.65, 0.42, 1.0, 0.45)
                            }

                            Row {
                                anchors.centerIn: parent
                                spacing: Math.round(ui.unit * 0.010)

                                Rectangle {
                                    width: Math.round(ui.unit * 0.046)
                                    height: width
                                    radius: width / 2
                                    color: userList.currentIndex === index
                                           ? Qt.rgba(0.65, 0.42, 1.0, 0.22)
                                           : Qt.rgba(0.65, 0.42, 1.0, 0.13)
                                    border.width: 1
                                    border.color: Qt.rgba(0.78, 0.66, 1.0, 0.30)
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        visible: userItem.faceUrl.length > 0
                                        source: userItem.faceUrl
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: false
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: userItem.faceUrl.length === 0
                                        text: userItem.userReal.length > 0
                                              ? userItem.userReal.charAt(0).toUpperCase() : ""
                                        color: root.highlight
                                        renderType: Text.NativeRendering
                                        font.family: root.fontFamily
                                        font.pixelSize: Math.round(ui.unit * 0.019)
                                        font.weight: Font.Medium
                                    }
                                }

                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 1

                                    Text {
                                        text: userItem.userReal
                                        color: root.text
                                        renderType: Text.NativeRendering
                                        font.family: root.fontFamily
                                        font.pixelSize: Math.round(ui.unit * 0.0155)
                                        font.weight: Font.Medium
                                        elide: Text.ElideRight
                                        width: Math.min(implicitWidth,
                                                        Math.round(ui.unit * 0.14))
                                    }

                                    Text {
                                        text: "ACCOUNT"
                                        color: root.muted
                                        renderType: Text.NativeRendering
                                        font.family: root.fontFamily
                                        font.pixelSize: Math.round(ui.unit * 0.0092)
                                        font.letterSpacing: Math.round(ui.unit * 0.0092 * 0.30)
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    userList.currentIndex = index;
                                    userList.forceActiveFocus();
                                    if (password.visible)
                                        password.forceActiveFocus();
                                }
                            }
                        }
                    }

                    QQC2.ComboBox {
                        id: sessionBox
                        Layout.preferredWidth: Math.round(ui.unit * 0.195)
                        Layout.preferredHeight: Math.round(ui.unit * 0.044)
                        model: sessionModel
                        textRole: "name"
                        currentIndex: Math.max(0, sessionModel.lastIndex)
                        font.family: root.fontFamily
                        font.pixelSize: Math.round(ui.unit * 0.0125)

                        background: Rectangle {
                            radius: height / 2
                            color: root.field
                            border.width: 1
                            border.color: sessionBox.activeFocus ? root.primary
                                                                 : Qt.rgba(1, 1, 1, 0.14)
                        }

                        contentItem: Text {
                            leftPadding: Math.round(ui.unit * 0.013)
                            rightPadding: Math.round(ui.unit * 0.022)
                            text: sessionBox.displayText
                            color: root.text
                            font: sessionBox.font
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                        }

                        indicator: Image {
                            x: sessionBox.width - width - Math.round(ui.unit * 0.012)
                            y: (sessionBox.height - height) / 2
                            width: Math.round(ui.unit * 0.011)
                            height: Math.round(width * 0.62)
                            source: "chevron-down.png"
                            opacity: 0.72
                        }

                        delegate: QQC2.ItemDelegate {
                            id: sessionItem
                            width: sessionBox.width
                            height: Math.round(ui.unit * 0.043)
                            highlighted: sessionBox.highlightedIndex === index

                            contentItem: Text {
                                leftPadding: Math.round(ui.unit * 0.014)
                                text: sessionBox.textAt(index)
                                color: root.text
                                font.family: root.fontFamily
                                font.pixelSize: Math.round(ui.unit * 0.0125)
                                verticalAlignment: Text.AlignVCenter
                            }

                            background: Rectangle {
                                radius: Math.round(ui.unit * 0.008)
                                color: sessionItem.highlighted ? root.primarySoft : "transparent"
                            }
                        }

                        popup: QQC2.Popup {
                            y: sessionBox.height + Math.round(ui.unit * 0.006)
                            width: sessionBox.width
                            padding: Math.round(ui.unit * 0.005)

                            background: Rectangle {
                                radius: Math.round(ui.unit * 0.012)
                                color: "#141020"
                                border.width: 1
                                border.color: root.hairline
                            }

                            contentItem: ListView {
                                implicitHeight: contentHeight
                                model: sessionBox.delegateModel
                                currentIndex: sessionBox.highlightedIndex
                                clip: true
                            }
                        }
                    }
                }

                // ---- password + log in ---------------------------------
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(ui.unit * 0.010)

                    QQC2.TextField {
                        id: password
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.round(ui.unit * 0.048)
                        visible: root.needsPassword
                        echoMode: TextInput.Password
                        placeholderText: ""
                        color: root.text
                        selectionColor: root.primary
                        selectedTextColor: root.bg
                        font.family: root.fontFamily
                        font.pixelSize: Math.round(ui.unit * 0.0145)
                        leftPadding: Math.round(ui.unit * 0.018)
                        rightPadding: Math.round(ui.unit * 0.018)
                        verticalAlignment: TextInput.AlignVCenter

                        // Drawn separately from placeholderText so the mask state
                        // can never turn the hint itself into dots.
                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(ui.unit * 0.018)
                            anchors.rightMargin: Math.round(ui.unit * 0.018)
                            visible: password.text.length === 0
                            text: "PASSWORD"
                            color: root.muted
                            opacity: 0.9
                            renderType: Text.NativeRendering
                            font.family: root.fontFamily
                            font.pixelSize: Math.round(ui.unit * 0.0125)
                            font.letterSpacing: Math.round(ui.unit * 0.0125 * 0.24)
                            verticalAlignment: Text.AlignVCenter
                        }

                        background: Rectangle {
                            radius: height / 2
                            color: root.field
                            border.width: 1
                            border.color: password.activeFocus ? root.primary : root.hairline
                        }

                        onAccepted: root.attemptLogin()
                        onTextChanged: root.errorText = ""

                        KeyNavigation.tab: loginButton
                        KeyNavigation.backtab: sessionBox
                    }

                    Rectangle {
                        id: loginButton
                        Layout.fillWidth: !root.needsPassword
                        Layout.preferredWidth: root.needsPassword
                                               ? Math.round(ui.unit * 0.125) : 0
                        Layout.preferredHeight: Math.round(ui.unit * 0.048)
                        radius: height / 2
                        color: area.pressed ? "#8c53e0"
                               : (area.containsMouse ? "#b483ff" : root.primary)
                        border.width: loginButton.activeFocus ? 2 : 0
                        border.color: root.highlight
                        activeFocusOnTab: true

                        Behavior on color {
                            ColorAnimation { duration: 130 }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "LOG IN"
                            color: root.bg
                            renderType: Text.NativeRendering
                            font.family: root.fontFamily
                            font.pixelSize: Math.round(ui.unit * 0.0125)
                            font.weight: Font.DemiBold
                            font.letterSpacing: Math.round(ui.unit * 0.0125 * 0.20)
                        }

                        MouseArea {
                            id: area
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.attemptLogin()
                        }

                        Keys.onReturnPressed: root.attemptLogin()
                        Keys.onEnterPressed: root.attemptLogin()
                        Keys.onSpacePressed: root.attemptLogin()

                        KeyNavigation.tab: sessionBox
                        KeyNavigation.backtab: password
                    }
                }

                // ---- feedback ------------------------------------------
                Text {
                    id: errorLabel
                    Layout.fillWidth: true
                    visible: text.length > 0
                    Layout.preferredHeight: visible ? Math.round(ui.unit * 0.016) : 0
                    text: root.errorText
                    color: "#ff9db0"
                    renderType: Text.NativeRendering
                    font.family: root.fontFamily
                    font.pixelSize: Math.round(ui.unit * 0.0105)
                    font.letterSpacing: Math.round(ui.unit * 0.0105 * 0.16)
                    verticalAlignment: Text.AlignVCenter
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                }
            }
        }

        // ---- clock -------------------------------------------------------
        Column {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.leftMargin: Math.round(ui.unit * 0.045)
            anchors.bottomMargin: Math.round(ui.unit * 0.040)
            spacing: Math.round(ui.unit * 0.002)

            Text {
                text: Qt.formatTime(root.now, "HH:mm")
                color: root.text
                renderType: Text.NativeRendering
                font.family: root.fontFamily
                font.pixelSize: Math.round(ui.unit * 0.026)
                font.weight: Font.Light
                font.letterSpacing: Math.round(ui.unit * 0.026 * 0.06)
            }

            Text {
                text: Qt.formatDate(root.now, "dddd d MMMM").toUpperCase()
                color: root.muted
                renderType: Text.NativeRendering
                font.family: root.fontFamily
                font.pixelSize: Math.round(ui.unit * 0.0098)
                font.letterSpacing: Math.round(ui.unit * 0.0098 * 0.24)
            }
        }

        // ---- power -------------------------------------------------------
        Row {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: Math.round(ui.unit * 0.040)
            anchors.bottomMargin: Math.round(ui.unit * 0.036)
            spacing: Math.round(ui.unit * 0.006)

            PowerButton {
                width: Math.round(ui.unit * 0.042)
                height: width
                iconSource: "suspend.png"
                tip: "Suspend"
                visible: true
                enabled: sddm.canSuspend
                onClicked: sddm.suspend()
            }

            PowerButton {
                width: Math.round(ui.unit * 0.042)
                height: width
                iconSource: "reboot.png"
                tip: "Restart"
                visible: true
                enabled: sddm.canReboot
                onClicked: sddm.reboot()
            }

            PowerButton {
                width: Math.round(ui.unit * 0.042)
                height: width
                iconSource: "power.png"
                tip: "Shut down"
                visible: true
                enabled: sddm.canPowerOff
                onClicked: sddm.powerOff()
            }
        }
    }

    // ======================================================================
    // model helpers
    // ======================================================================
    readonly property string accountName: {
        // depend on the list so this re-evaluates after the model populates
        var item = userList.currentItem;
        if (item && item.userName)
            return item.userName;
        return userModel.lastUser || "";
    }

    readonly property string accountRealName: {
        var item = userList.currentItem;
        if (item && item.userReal)
            return item.userReal;
        return userModel.lastUser || "";
    }

    readonly property bool needsPassword: {
        var item = userList.currentItem;
        if (item)
            return item.needsPassword;
        return true;
    }

    function attemptLogin() {
        if (!accountName || accountName.length === 0)
            return;
        root.errorText = "";
        if (!needsPassword) {
            sddm.login(accountName, "", Math.max(0, sessionBox.currentIndex));
            return;
        }
        sddm.login(accountName, password.text, Math.max(0, sessionBox.currentIndex));
    }

    Connections {
        target: sddm

        function onLoginFailed() {
            password.text = "";
            root.errorText = "AUTHENTICATION FAILED — TRY AGAIN";
            password.forceActiveFocus();
        }

        function onLoginSucceeded() {
            root.errorText = "";
        }
    }

    Component.onCompleted: {
        // never inherit a value from the test harness or a previous session
        password.text = "";
        if (password.visible)
            password.forceActiveFocus();
    }
}
