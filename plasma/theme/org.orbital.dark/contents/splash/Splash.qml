/*
 * ORBITAL DARK — KDE Plasma 6 splash screen
 * SPDX-License-Identifier: MIT
 *
 * Lifecycle (Plasma Look-and-Feel API version 2)
 *   stage 1 / 2  the session is starting      -> run the reveal
 *   stage 5      the session is ready         -> fade out
 * The splash never delays the session: Plasma decides when to leave, and this
 * file only reacts. If Plasma skips straight from 0 to 5 (very fast boot) the
 * copy is revealed instantly and faded out rather than flashing empty.
 *
 * Cost model
 *   Every visual layer is a pre-rendered PNG. Per frame work is limited to a
 *   handful of opacity animations, three rotations and one x translation. No
 *   Canvas, no shaders, no runtime blur, no per-frame JavaScript.
 *
 * Strings are intentionally literal (single user, single language) so the
 * theme has no dependency on KLocalizedContext being injected.
 */

import QtQuick

Rectangle {
    id: root

    color: "#08070D"

    property int stage

    // Plasma reports 1 or 2 when the session starts. Start the reveal on
    // either so a slow-ish compositor never shows an empty frame.
    property bool started: false
    property bool instant: false
    property bool ending: false

    /*
     * Reduced motion.
     *
     * Qt has no cross-platform "reduce motion" query that a splash theme can
     * read at this lifecycle stage, so the switch is explicit: change this to
     * `true` for opacity-only cross-fades with no rotation, drift, twinkle or
     * light sweep, or set it from the install script.
     */
    property bool reducedMotion: false

    readonly property real unit: Math.min(width, height)

    // ---- layout (all proportional, so 1080p / 1440p / 4K all work) --------
    readonly property real emblemSize: Math.round(unit * 0.255)
    readonly property real emblemTop: Math.round(height * 0.035)

    readonly property real namePx: Math.round(unit * 0.080)
    readonly property real greetPx: Math.round(unit * 0.016)
    readonly property real motivPx: Math.round(unit * 0.015)
    readonly property real welcomePx: Math.round(unit * 0.019)
    readonly property real buildPx: Math.round(unit * 0.017)
    readonly property real prepPx: Math.round(unit * 0.014)

    readonly property real rowGreet: Math.round(unit * 0.024)
    readonly property real rowName: Math.round(unit * 0.092)
    readonly property real rowMotiv: Math.round(unit * 0.022)
    readonly property real rowWelcome: Math.round(unit * 0.026)
    readonly property real rowBuild: Math.round(unit * 0.024)
    readonly property real rowPrep: Math.round(unit * 0.022)

    readonly property real gap1: Math.round(unit * 0.006)
    readonly property real gap2: Math.round(unit * 0.010)
    readonly property real gap3: Math.round(unit * 0.014)
    readonly property real gap4: Math.round(unit * 0.003)
    readonly property real gap5: Math.round(unit * 0.010)

    // The lockup starts under the emblem and must clear the planet's limb,
    // which sits at roughly 63% of the height in the artwork.
    readonly property real textTop: emblemTop + emblemSize + Math.round(unit * 0.046)
    readonly property real yName: textTop + rowGreet + gap1
    readonly property real yMotiv: yName + rowName + gap2
    readonly property real yWelcome: yMotiv + rowMotiv + gap3
    readonly property real yBuild: yWelcome + rowWelcome + gap4
    readonly property real yPrep: yBuild + rowBuild + gap5

    // Rises used by the reveal. Kept as one value so "reduced motion" can
    // flatten every drift at once.
    readonly property real rise: reducedMotion ? 0 : Math.round(unit * 0.013)

    // ---- time of day ------------------------------------------------------
    readonly property int hour: new Date().getHours()

    readonly property string greeting: {
        if (hour >= 5 && hour < 12)
            return "GOOD MORNING";
        if (hour >= 12 && hour < 17)
            return "GOOD AFTERNOON";
        return "GOOD EVENING";
    }

    readonly property string motivation: {
        if (hour >= 5 && hour < 12)
            return "ANOTHER DAY. ANOTHER OPPORTUNITY.";
        if (hour >= 12 && hour < 17)
            return "STAY CURIOUS. KEEP BUILDING.";
        return "EVERY GREAT IDEA STARTS SOMEWHERE.";
    }

    function ms(value) {
        return (instant || reducedMotion) ? 1 : value;
    }

    function begin() {
        if (started)
            return;
        started = true;
        reveal.start();
    }

    function finish() {
        if (ending)
            return;
        ending = true;
        if (!started) {
            // Fast boot: the reveal never ran. Present the end state straight
            // away, hold it long enough to be readable, then leave.
            instant = true;
            started = true;
            content.opacity = 1;
            holdTimer.start();
            return;
        }
        outro.restart();
    }

    onStageChanged: {
        if (!started && stage >= 1 && stage < 5)
            begin();
        else if (stage >= 5)
            finish();
    }

    Component.onCompleted: {
        if (stage >= 5)
            finish();
        else if (stage >= 1)
            begin();
    }

    // Safety net only: if a future Plasma release never emits stage 1/2 we
    // still want to paint something. It does not hold the session open.
    Timer {
        interval: 2600
        repeat: false
        running: !root.started
        onTriggered: root.begin()
    }

    // Fast-boot path: give the instant end frame a moment, then fade normally.
    Timer {
        id: holdTimer
        interval: 320
        repeat: false
        onTriggered: {
            root.instant = false;
            outro.restart();
        }
    }

    // ======================================================================
    // everything visual lives here so one fade controls the whole splash
    // ======================================================================
    Item {
        id: content
        anchors.fill: parent
        opacity: 0

        // ---- backdrop ------------------------------------------------------
        Image {
            anchors.fill: parent
            source: "images/background.png"
            fillMode: Image.PreserveAspectCrop
            asynchronous: false
            smooth: true
        }

        // ---- star twinkle (two layers, out of phase) -----------------------
        Image {
            id: starsA
            anchors.fill: parent
            source: "images/stars-a.png"
            fillMode: Image.Stretch
            opacity: 0.42

            SequentialAnimation on opacity {
                running: root.started && !root.reducedMotion && !root.instant
                loops: Animation.Infinite
                NumberAnimation {
                    from: 0.42; to: 0.88
                    duration: 3100
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    from: 0.88; to: 0.42
                    duration: 3100
                    easing.type: Easing.InOutSine
                }
            }
        }

        Image {
            id: starsB
            anchors.fill: parent
            source: "images/stars-b.png"
            fillMode: Image.Stretch
            opacity: 0.30

            SequentialAnimation on opacity {
                running: root.started && !root.reducedMotion && !root.instant
                loops: Animation.Infinite
                NumberAnimation {
                    from: 0.30; to: 0.76
                    duration: 4700
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    from: 0.76; to: 0.30
                    duration: 4700
                    easing.type: Easing.InOutSine
                }
            }
        }

        // ---- legibility scrim ---------------------------------------------
        Image {
            anchors.fill: parent
            source: "images/scrim.png"
            fillMode: Image.Stretch
        }

        // ---- one faint specular sweep across the lockup --------------------
        Image {
            id: sweep
            width: parent.width
            height: Math.round(width * 1.25)     // the sweep PNG is 1920x2400
            y: Math.round((parent.height - height) / 2)
            x: -width
            source: "images/sweep.png"
            fillMode: Image.Stretch
            opacity: 0
            visible: !root.reducedMotion
        }

        // ==================================================================
        // emblem: orbits, pulse, loader
        // ==================================================================
        Item {
            id: emblem
            width: root.emblemSize
            height: root.emblemSize
            x: Math.round((parent.width - width) / 2)
            y: root.emblemTop
            opacity: 0
            scale: root.reducedMotion ? 1 : 0.94

            // breathing core light
            Image {
                anchors.centerIn: parent
                width: Math.round(parent.width * 0.56)
                height: width
                source: "images/glow-core-512.png"
                asynchronous: false
                opacity: 0.22

                SequentialAnimation on opacity {
                    running: root.started && !root.reducedMotion && !root.instant
                    loops: Animation.Infinite
                    NumberAnimation {
                        from: 0.22; to: 0.46
                        duration: 2400
                        easing.type: Easing.InOutSine
                    }
                    NumberAnimation {
                        from: 0.46; to: 0.22
                        duration: 2400
                        easing.type: Easing.InOutSine
                    }
                }
            }

            // static structure
            Image {
                id: emblemPlate
                anchors.fill: parent
                source: "images/emblem-1024.png"
                asynchronous: false

                SequentialAnimation on scale {
                    running: root.started && !root.reducedMotion && !root.instant
                    loops: Animation.Infinite
                    NumberAnimation {
                        from: 1.0; to: 1.018
                        duration: 3400
                        easing.type: Easing.InOutSine
                    }
                    NumberAnimation {
                        from: 1.018; to: 1.0
                        duration: 3400
                        easing.type: Easing.InOutSine
                    }
                }
            }

            // slow orbital rotation of the faint paths
            Image {
                anchors.fill: parent
                source: "images/orbits-faint-1024.png"
                asynchronous: false
                opacity: 0.9

                RotationAnimator on rotation {
                    from: 0; to: 360
                    duration: 96000
                    loops: Animation.Infinite
                    running: root.started && !root.reducedMotion && !root.instant
                }
            }

            // counter-rotating hairline: depth parallax
            Image {
                anchors.fill: parent
                source: "images/arc-inner-1024.png"
                asynchronous: false
                opacity: 0.8

                RotationAnimator on rotation {
                    from: 0; to: -360
                    duration: 23000
                    loops: Animation.Infinite
                    running: root.started && !root.reducedMotion && !root.instant
                }
            }

            // the loader: one comet sweep, clockwise
            Image {
                anchors.fill: parent
                source: "images/arc-outer-1024.png"
                asynchronous: false

                RotationAnimator on rotation {
                    from: 0; to: 360
                    duration: 5200
                    loops: Animation.Infinite
                    running: root.started && !root.reducedMotion && !root.instant
                }
            }

            // and a bright satellite on the ring, so the loading state reads
            // even when the comet's tail is faint
            Item {
                id: satellite
                anchors.fill: parent

                RotationAnimator on rotation {
                    from: 0; to: 360
                    duration: 5200
                    loops: Animation.Infinite
                    running: root.started && !root.reducedMotion && !root.instant
                }

                Image {
                    width: Math.round(parent.width * 0.085)
                    height: width
                    x: Math.round((parent.width - width) / 2)
                    // outer ring radius is 0.45 of the width from the centre
                    y: Math.round(parent.height * 0.5 - parent.width * 0.45 - height / 2)
                    source: "images/orbit-dot-96.png"
                    asynchronous: false
                }
            }
        }

        // ==================================================================
        // type lockup
        // ==================================================================
        Item {
            id: greetingRow
            width: parent.width
            height: root.rowGreet
            y: root.textTop
            opacity: 0

            Text {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 0
                text: root.greeting
                color: "#C8A8FF"
                opacity: 0.9
                renderType: Text.NativeRendering
                font.family: "Ubuntu Sans"
                font.pixelSize: root.greetPx
                font.weight: Font.Medium
                font.letterSpacing: Math.round(root.greetPx * 0.34)
                anchors.horizontalCenterOffset: -Math.round(font.letterSpacing / 2)

                transform: Translate { id: greetingShift; y: root.rise }
            }
        }

        // halo behind the name (pre-rendered, no runtime blur)
        Image {
            id: nameGlow
            x: Math.round((parent.width - width) / 2)
            width: Math.round(parent.width * 0.46)
            height: Math.round(root.rowName * 2.5)
            y: Math.round(root.yName + root.rowName / 2 - height / 2)
            source: "images/name-glow.png"
            fillMode: Image.Stretch
            opacity: 0
        }

        Item {
            id: nameRow
            width: parent.width
            height: root.rowName
            y: root.yName
            opacity: 0
            scale: root.reducedMotion ? 1 : 0.985

            Text {
                anchors.centerIn: parent
                text: "BEZALEEL"
                color: "#F5F0FF"
                renderType: Text.NativeRendering
                font.family: "Ubuntu Sans"
                font.pixelSize: root.namePx
                font.weight: Font.Light
                font.letterSpacing: Math.round(root.namePx * 0.26)
                // letter-spacing adds a trailing gap; re-centre the glyphs
                anchors.horizontalCenterOffset: -Math.round(font.letterSpacing / 2)

                transform: Translate { id: nameShift; y: root.rise }

                Accessible.role: Accessible.StaticText
                Accessible.name: "BEZALEEL"
            }
        }

        Item {
            id: motivRow
            width: parent.width
            height: root.rowMotiv
            y: root.yMotiv
            opacity: 0

            Text {
                anchors.centerIn: parent
                text: root.motivation
                color: "#C8A8FF"
                opacity: 0.92
                renderType: Text.NativeRendering
                font.family: "Ubuntu Sans"
                font.pixelSize: root.motivPx
                font.weight: Font.Normal
                font.letterSpacing: Math.round(root.motivPx * 0.24)
                anchors.horizontalCenterOffset: -Math.round(font.letterSpacing / 2)

                transform: Translate { id: motivShift; y: root.rise }
            }
        }

        Item {
            id: welcomeRow
            width: parent.width
            height: root.rowWelcome
            y: root.yWelcome
            opacity: 0

            Text {
                anchors.centerIn: parent
                text: "WELCOME BACK."
                color: "#E7D7FF"
                renderType: Text.NativeRendering
                font.family: "Ubuntu Sans"
                font.pixelSize: root.welcomePx
                font.weight: Font.Medium
                font.letterSpacing: Math.round(root.welcomePx * 0.22)
                anchors.horizontalCenterOffset: -Math.round(font.letterSpacing / 2)

                transform: Translate { id: welcomeShift; y: root.rise }
            }
        }

        Item {
            id: buildRow
            width: parent.width
            height: root.rowBuild
            y: root.yBuild
            opacity: 0

            Text {
                anchors.centerIn: parent
                text: "TIME TO BUILD SOMETHING EXTRAORDINARY."
                color: "#A99BBF"
                renderType: Text.NativeRendering
                font.family: "Ubuntu Sans"
                font.pixelSize: root.buildPx
                font.weight: Font.Normal
                font.letterSpacing: Math.round(root.buildPx * 0.22)
                anchors.horizontalCenterOffset: -Math.round(font.letterSpacing / 2)

                transform: Translate { id: buildShift; y: root.rise }
            }
        }

        // status line + three loader dots
        Item {
            id: prepRow
            width: parent.width
            height: root.rowPrep
            y: root.yPrep
            opacity: 0

            Text {
                id: prepText
                anchors.verticalCenter: parent.verticalCenter
                anchors.horizontalCenter: parent.horizontalCenter
                // dots live to the left, so nudge the caption right of centre
                anchors.horizontalCenterOffset: Math.round(root.prepPx * 2.2)
                text: "PREPARING YOUR WORKSPACE..."
                color: "#A99BBF"
                renderType: Text.NativeRendering
                font.family: "Ubuntu Sans"
                font.pixelSize: root.prepPx
                font.weight: Font.Normal
                font.letterSpacing: Math.round(root.prepPx * 0.28)

                transform: Translate { id: prepShift; y: root.rise }
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: prepText.left
                anchors.rightMargin: Math.round(root.prepPx * 0.9)
                spacing: Math.round(root.prepPx * 0.45)

                Repeater {
                    model: 3
                    Rectangle {
                        width: Math.round(root.prepPx * 0.30)
                        height: width
                        radius: width / 2
                        color: "#C8A8FF"
                        opacity: 0.25

                        SequentialAnimation on opacity {
                            running: root.started && !root.reducedMotion && !root.instant
                            loops: Animation.Infinite
                            PauseAnimation { duration: index * 260 }
                            NumberAnimation {
                                from: 0.20; to: 0.95
                                duration: 420
                                easing.type: Easing.InOutSine
                            }
                            NumberAnimation {
                                from: 0.95; to: 0.20
                                duration: 780
                                easing.type: Easing.InOutSine
                            }
                        }
                    }
                }
            }
        }
    }

    // ======================================================================
    // reveal choreography
    // ======================================================================
    SequentialAnimation {
        id: reveal
        running: false

        // whole composite fades up out of the panel colour
        NumberAnimation {
            target: content
            property: "opacity"
            from: 0
            to: 1
            duration: root.ms(700)
            easing.type: Easing.OutCubic
        }

        PauseAnimation { duration: root.ms(140) }

        // greeting
        ParallelAnimation {
            NumberAnimation {
                target: greetingRow
                property: "opacity"
                from: 0
                to: 1
                duration: root.ms(460)
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: greetingShift
                property: "y"
                from: root.rise
                to: 0
                duration: root.ms(520)
                easing.type: Easing.OutCubic
            }
        }
    }

    // The rest of the lockup reveals on independent tracks so the copy unfolds
    // rather than appearing as one block.
    SequentialAnimation {
        running: root.started
        PauseAnimation { duration: root.ms(360) }
        ParallelAnimation {
            NumberAnimation {
                target: emblem
                property: "opacity"
                from: 0
                to: 1
                duration: root.ms(900)
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: emblem
                property: "scale"
                from: root.reducedMotion ? 1 : 0.94
                to: 1
                duration: root.ms(1400)
                easing.type: Easing.OutCubic
            }
        }
    }

    SequentialAnimation {
        running: root.started
        PauseAnimation { duration: root.ms(1080) }
        ParallelAnimation {
            NumberAnimation {
                target: nameRow
                property: "opacity"
                from: 0
                to: 1
                duration: root.ms(700)
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: nameShift
                property: "y"
                from: root.rise
                to: 0
                duration: root.ms(780)
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: nameRow
                property: "scale"
                from: root.reducedMotion ? 1 : 0.985
                to: 1
                duration: root.ms(900)
                easing.type: Easing.OutCubic
            }
            SequentialAnimation {
                PauseAnimation { duration: root.ms(120) }
                NumberAnimation {
                    target: nameGlow
                    property: "opacity"
                    from: 0
                    to: 0.85
                    duration: root.ms(900)
                    easing.type: Easing.OutCubic
                }
            }
        }
    }

    SequentialAnimation {
        running: root.started
        PauseAnimation { duration: root.ms(1420) }
        ParallelAnimation {
            NumberAnimation {
                target: motivRow
                property: "opacity"
                from: 0
                to: 1
                duration: root.ms(520)
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: motivShift
                property: "y"
                from: root.rise
                to: 0
                duration: root.ms(600)
                easing.type: Easing.OutCubic
            }
        }
    }

    SequentialAnimation {
        running: root.started
        PauseAnimation { duration: root.ms(1720) }
        ParallelAnimation {
            NumberAnimation {
                target: welcomeRow
                property: "opacity"
                from: 0
                to: 1
                duration: root.ms(420)
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: welcomeShift
                property: "y"
                from: root.rise
                to: 0
                duration: root.ms(500)
                easing.type: Easing.OutCubic
            }
        }
    }

    SequentialAnimation {
        running: root.started
        PauseAnimation { duration: root.ms(1940) }
        ParallelAnimation {
            NumberAnimation {
                target: buildRow
                property: "opacity"
                from: 0
                to: 1
                duration: root.ms(450)
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: buildShift
                property: "y"
                from: root.rise
                to: 0
                duration: root.ms(520)
                easing.type: Easing.OutCubic
            }
        }
    }

    SequentialAnimation {
        running: root.started
        PauseAnimation { duration: root.ms(2200) }
        ParallelAnimation {
            NumberAnimation {
                target: prepRow
                property: "opacity"
                from: 0
                to: 1
                duration: root.ms(420)
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: prepShift
                property: "y"
                from: root.rise
                to: 0
                duration: root.ms(460)
                easing.type: Easing.OutCubic
            }
        }
    }

    // gentle halo breathing once the name is on screen
    SequentialAnimation {
        running: root.started && !root.reducedMotion && !root.instant
        PauseAnimation { duration: root.ms(2050) }
        loops: Animation.Infinite
        NumberAnimation {
            target: nameGlow
            property: "opacity"
            from: 0.85; to: 0.60
            duration: 3000
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            target: nameGlow
            property: "opacity"
            from: 0.60; to: 0.85
            duration: 3000
            easing.type: Easing.InOutSine
        }
    }

    // light sweep across the lockup
    SequentialAnimation {
        running: root.started && !root.reducedMotion && !root.instant
        PauseAnimation { duration: root.ms(1900) }
        PropertyAnimation {
            target: sweep
            property: "opacity"
            from: 0
            to: 1
            duration: root.ms(260)
            easing.type: Easing.InOutSine
        }
        ParallelAnimation {
            NumberAnimation {
                target: sweep
                property: "x"
                from: -sweep.width
                to: sweep.width
                duration: root.ms(1450)
                easing.type: Easing.InOutSine
            }
            SequentialAnimation {
                PauseAnimation { duration: root.ms(1000) }
                NumberAnimation {
                    target: sweep
                    property: "opacity"
                    from: 1
                    to: 0
                    duration: root.ms(450)
                    easing.type: Easing.InOutSine
                }
            }
        }
    }

    // ======================================================================
    // outro
    // ======================================================================
    SequentialAnimation {
        id: outro
        running: false
        NumberAnimation {
            target: content
            property: "opacity"
            from: 1
            to: 0
            duration: root.ms(420)
            easing.type: Easing.InCubic
        }
    }
}
