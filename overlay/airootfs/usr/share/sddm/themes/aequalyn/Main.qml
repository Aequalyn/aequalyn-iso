// Aequalyn login screens (SDDM, Qt 6). One screen, five looks: theme.conf picks the style
// (horizon, equinox, basalt, tide, dawn) and the colours, so every Aequalyn login screen is
// this file and behaves the same: the last user and session, the password, Caps Lock,
// switching user and session, and suspend, restart and shut down.
// Plain QtQuick only (no SddmComponents), so it looks the same on every system.
import QtQuick
import QtQuick.Shapes

Rectangle {
    id: root
    width: 1920
    height: 1080

    // ---- the theme's settings (SDDM hands them over as strings) -------------------------
    function cfg(key, fallback) {
        if (typeof config === "undefined" || config === null) return fallback
        const v = config[key]
        return (v === undefined || v === null || String(v) === "") ? fallback : v
    }
    function cfgBool(key, fallback) {
        const v = cfg(key, fallback)
        return v === true || String(v).toLowerCase() === "true"
    }
    readonly property string style: String(cfg("style", "horizon"))
    readonly property color bg: cfg("background", "#121515")
    readonly property color bg2: cfg("background2", "#1a2a2d")
    readonly property color surface: cfg("surface", "#1a1f1f")
    readonly property color ink: cfg("text", "#dde5e3")
    readonly property color muted: cfg("muted", "#6c7a78")
    readonly property color accent: cfg("accent", "#4fc1b0")
    readonly property color warm: cfg("warm", "#e6d6a3")
    readonly property bool use24h: cfgBool("use24HourClock", true)
    // what moves (theme.conf animate=, any of: rings, waves, mark): rings spread out from the
    // mark, the horizon's waves drift, the mark draws itself in and then breathes
    readonly property string animate: String(cfg("animate", ""))
    // the logo: the ae mark or the aequalyn name, one of them (theme.conf logo=ae|aequalyn)
    // what is behind (theme.conf scene=, any of: rings, waves, aurora, orbit, beams, grid, stars)
    readonly property string scene: String(cfg("scene", (style === "horizon" || style === "tide" || style === "dawn") ? "rings,waves" : ""))
    function has(what) { return root.scene.split(",").map(x => x.trim()).indexOf(what) >= 0 }
    // one clock for every loop: a minute, and each effect turns a whole number of times in it,
    // so nothing jumps when it starts again
    property real t: 0
    NumberAnimation on t { from: 0; to: 1; duration: 60000; loops: Animation.Infinite; running: root.animate !== "" || root.scene.match(/aurora|orbit|beams|grid|stars/) !== null }
    readonly property real tau: Math.PI * 2
    readonly property string logo: String(cfg("logo", "ae")) === "aequalyn" ? "aequalyn" : "ae"
    function moves(what) { return root.animate.split(",").map(x => x.trim()).indexOf(what) >= 0 }
    readonly property string font: aequalynFont.status === FontLoader.Ready ? aequalynFont.name : "sans-serif"
    readonly property real s: Math.min(width / 1920, height / 1080)   // one scale for every size

    color: bg
    FontLoader { id: aequalynFont; source: "Aequalyn-Regular.ttf" }

    // ---- users and sessions ------------------------------------------------------------
    property int userIndex: 0
    property int sessionIndex: (typeof sessionModel !== "undefined" && sessionModel && sessionModel.lastIndex >= 0) ? sessionModel.lastIndex : 0
    readonly property int userCount: users.count
    readonly property int sessionCount: sessions.count
    readonly property string userName: users.count ? users.itemAt(Math.min(userIndex, users.count - 1)).uname : ""
    readonly property string userLabel: {
        if (!users.count) return ""
        const it = users.itemAt(Math.min(userIndex, users.count - 1))
        return it.real !== "" ? it.real : it.uname
    }
    readonly property string sessionName: sessions.count ? sessions.itemAt(Math.min(sessionIndex, sessions.count - 1)).sname : ""
    Item {
        visible: false
        Repeater {
            id: users
            model: (typeof userModel !== "undefined") ? userModel : null
            delegate: Item { property string uname: model.name || ""; property string real: model.realName || "" }
            onCountChanged: root.pickLastUser()
        }
        Repeater {
            id: sessions
            model: (typeof sessionModel !== "undefined") ? sessionModel : null
            delegate: Item { property string sname: model.name || "" }
        }
    }
    function pickLastUser() {
        if (typeof userModel === "undefined" || !userModel) return
        for (let i = 0; i < users.count; i++)
            if (users.itemAt(i) && users.itemAt(i).uname === userModel.lastUser) { userIndex = i; return }
    }
    function nextUser() { if (userCount > 1) { userIndex = (userIndex + 1) % userCount; password.text = ""; failed = false } }
    function nextSession() { if (sessionCount > 1) sessionIndex = (sessionIndex + 1) % sessionCount }

    // ---- signing in ----------------------------------------------------------------------
    property bool busy: false
    property bool failed: false
    function login() {
        if (busy || userName === "") return
        busy = true; failed = false
        sddm.login(userName, password.text, sessionIndex)
    }
    Connections {
        target: (typeof sddm !== "undefined") ? sddm : null
        function onLoginFailed() { root.busy = false; root.failed = true; password.text = ""; password.forceActiveFocus(); shake.start() }
        function onLoginSucceeded() { root.busy = false }
    }
    readonly property bool capsLock: (typeof keyboard !== "undefined" && keyboard) ? !!keyboard.capsLock : false

    // ---- the clock ------------------------------------------------------------------------
    property date now: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }
    readonly property string timeText: Qt.formatTime(now, use24h ? "HH:mm" : "h:mm")
    readonly property string dateText: Qt.formatDate(now, "dddd, d MMMM")

    // ---- the backgrounds ------------------------------------------------------------------
    // rings around the mark, as on the Aequalyn wallpapers (spreading out, with animate=rings)
    Item {
        id: rings
        anchors.fill: parent
        visible: root.has("rings")
        opacity: root.style === "dawn" ? 0.5 : 0.35
        readonly property real cx: root.lay.rings ? root.lay.rings[0] : root.logoCx
        readonly property real cy: root.lay.rings ? root.lay.rings[1] : root.logoCy
        readonly property real step: 26 * root.s
        property real grow: 0          // 0..1: a ring moves out to the next one's place
        NumberAnimation on grow { from: 0; to: 1; duration: 2600; loops: Animation.Infinite; running: root.moves("rings") && rings.visible }
        Repeater {
            model: root.s > 0 ? Math.ceil(Math.max(root.width, root.height) / (26 * root.s)) : 0
            delegate: Rectangle {
                required property int index
                readonly property real r: 60 * root.s + (index + rings.grow) * rings.step
                x: rings.cx - r; y: rings.cy - r; width: r * 2; height: r * 2; radius: r
                color: "transparent"
                border.width: 1
                border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, Math.max(0.05, 0.5 - r / (root.width * 0.9)))
                // the innermost fades in as it leaves the mark, so the loop has no seam
                opacity: index === 0 ? rings.grow : 1
            }
        }
    }
    // the horizon: lines that cross the foot of the screen (moving, in Tide)
    Canvas {
        id: waves
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        height: parent.height * 0.34
        visible: root.has("waves")
        property real phase: 0
        // about 30 frames a second, and only this strip of the screen is redrawn
        Timer {
            interval: 33; repeat: true
            running: waves.visible && (root.style === "tide" || root.moves("waves"))
            onTriggered: { waves.phase = (waves.phase + Math.PI * 2 / (24000 / 33)) % (Math.PI * 2); waves.requestPaint() }
        }
        onPaint: {
            const c = getContext("2d"); c.reset()
            for (let k = 0; k < 14; k++) {
                c.beginPath()
                const amp = height * (0.10 + 0.05 * Math.sin(k * 1.7)), base = height * (0.45 + 0.03 * k)
                for (let x = 0; x <= width; x += 8) {
                    const y = base + amp * Math.sin(x / width * Math.PI * (2 + k % 3) + phase * (k % 2 ? 1 : -1) + k)
                    if (x === 0) c.moveTo(x, y); else c.lineTo(x, y)
                }
                c.strokeStyle = Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.10 + 0.04 * (k % 4))
                c.lineWidth = 1.4; c.stroke()
            }
        }
        onWidthChanged: requestPaint(); onHeightChanged: requestPaint()
        Connections { target: root; function onStyleChanged() { waves.requestPaint() } }
    }
    // Equinox: night and day, side by side, the horizon between them
    Rectangle {
        visible: root.style === "equinox"
        anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right
        width: parent.width / 2
        gradient: Gradient {
            GradientStop { position: 0; color: root.bg2 }
            GradientStop { position: 1; color: Qt.darker(root.bg2, 1.25) }
        }
        Rectangle { width: 2 * root.s; anchors.top: parent.top; anchors.bottom: parent.bottom; color: root.warm; opacity: 0.55 }
    }

    // Aurora: soft bands of colour drifting slowly across the night
    Item {
        anchors.fill: parent
        visible: root.has("aurora")
        Repeater {
            model: 3
            delegate: Shape {
                required property int index
                readonly property real r: root.width * (0.55 - index * 0.08)
                readonly property real k: index + 1
                width: r * 2; height: r * 2
                x: root.width * (0.5 + 0.28 * Math.sin(root.tau * root.t * k + index * 2.1)) - r
                y: root.height * (0.45 + 0.22 * Math.cos(root.tau * root.t * (k + 1) + index)) - r
                opacity: 0.55
                ShapePath {
                    strokeWidth: -1
                    fillGradient: RadialGradient {
                        centerX: r; centerY: r; centerRadius: r; focalX: r; focalY: r
                        GradientStop { position: 0; color: Qt.rgba((index === 1 ? root.warm : root.accent).r, (index === 1 ? root.warm : root.accent).g, (index === 1 ? root.warm : root.accent).b, 0.32) }
                        GradientStop { position: 1; color: "transparent" }
                    }
                    PathAngleArc { centerX: r; centerY: r; radiusX: r; radiusY: r; startAngle: 0; sweepAngle: 360 }
                }
            }
        }
    }
    // Lumen: beams of light sweeping slowly across
    Item {
        anchors.fill: parent
        visible: root.has("beams")
        clip: true
        Repeater {
            model: 6
            delegate: Rectangle {
                required property int index
                width: (90 + index * 24) * root.s; height: root.height * 1.6
                y: -root.height * 0.3
                x: ((index / 6 + root.t * 2) % 1) * root.width * 1.5 - root.width * 0.25
                rotation: 16
                opacity: 0.5 + 0.5 * Math.sin(root.tau * root.t * (3 + index) + index)
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 0.5; color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.10) }
                    GradientStop { position: 1; color: "transparent" }
                }
            }
        }
    }
    // Mosaic: a field of tiles, a wave of light running through it
    Item {
        id: mosaic
        anchors.fill: parent
        visible: root.has("grid")
        readonly property real cell: 84 * root.s
        readonly property int cols: cell > 0 ? Math.ceil(width / cell) : 0
        readonly property int rows: cell > 0 ? Math.ceil(height / cell) : 0
        Repeater {
            model: mosaic.visible ? mosaic.cols * mosaic.rows : 0
            delegate: Rectangle {
                required property int index
                readonly property int cx: index % mosaic.cols
                readonly property int cy: Math.floor(index / mosaic.cols)
                x: cx * mosaic.cell + 3 * root.s; y: cy * mosaic.cell + 3 * root.s
                width: mosaic.cell - 6 * root.s; height: width; radius: 8 * root.s
                color: root.accent
                opacity: 0.03 + 0.16 * Math.pow(Math.max(0, Math.sin(root.tau * root.t * 6 - (cx + cy) * 0.35)), 3)
            }
        }
    }
    // Nocturne: stars that twinkle and drift
    Item {
        anchors.fill: parent
        visible: root.has("stars")
        Repeater {
            model: 150
            delegate: Rectangle {
                required property int index
                // a place of its own for each star, the same every time
                readonly property real hx: (Math.sin(index * 12.9898) * 43758.5453) % 1
                readonly property real hy: (Math.sin(index * 78.233) * 12543.123) % 1
                readonly property real fx: Math.abs(hx)
                readonly property real fy: Math.abs(hy)
                width: (1.5 + (index % 4)) * root.s; height: width; radius: width / 2
                color: index % 7 === 0 ? root.warm : root.ink
                x: ((fx + root.t * (index % 3 + 1)) % 1) * root.width
                y: fy * root.height * 0.85
                opacity: 0.25 + 0.6 * Math.abs(Math.sin(root.tau * root.t * (5 + index % 9) + index))
            }
        }
    }

    // ---- the mark, drawn from the logo's own geometry --------------------------------------
    component Mark: Item {
        id: mk
        property color color: root.ink
        property bool lines: false
        property real drawn: 1          // 0..1, how much of the mark is drawn (the draw-in)
        onDrawnChanged: markCanvas.requestPaint()
        property real k: width / 320
        implicitWidth: 160; implicitHeight: lines ? width * 0.83 : width * 0.57
        Canvas {
            id: markCanvas
            anchors.fill: parent
            onPaint: {
                const c = getContext("2d"); c.reset()
                c.scale(mk.k, mk.k); c.translate(-100, -141)
                c.strokeStyle = mk.color; c.lineWidth = 29.7; c.lineCap = "butt"
                // drawn in order: the a's ring, its stem, the bar, the e's arc, then the lines
                const part = (from, to) => Math.max(0, Math.min(1, (mk.drawn - from) / (to - from)))
                const a = part(0, 0.45), stem = part(0.45, 0.55), bar = part(0.55, 0.65), e = part(0.65, 1)
                if (a > 0) { c.beginPath(); c.arc(188.8, 225.3, 64, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * a); c.stroke() }
                if (stem > 0) { c.beginPath(); c.moveTo(252.8, 225.3); c.lineTo(252.8, 225.3 + 78.8 * stem); c.stroke() }
                if (bar > 0) { c.beginPath(); c.moveTo(252.8, 225.3); c.lineTo(252.8 + 128 * bar, 225.3); c.stroke() }
                c.lineCap = "round"
                if (e > 0) { c.beginPath(); c.arc(316.8, 225.3, 64, 0, -Math.PI * 1.778 * e, true); c.stroke() }
                const fade = part(0.9, 1)
                if (mk.lines && fade > 0) {
                    c.lineWidth = 16.3
                    const ls = [[110, 395.6, 326.4, 1], [176.6, 335.4, 360.6, 0.7], [209.9, 302.1, 391.8, 0.45]]
                    for (const l of ls) {
                        c.globalAlpha = l[3] * fade; c.strokeStyle = l === ls[0] ? root.warm : mk.color
                        c.beginPath(); c.moveTo(l[0], l[2]); c.lineTo(l[1], l[2]); c.stroke()
                    }
                }
                c.globalAlpha = 1
            }
            onWidthChanged: requestPaint()
        }
    }

    // ---- pieces every style uses ------------------------------------------------------------
    component Pill: Rectangle {
        property alias label: pillText.text
        signal clicked()
        height: 34 * root.s; width: pillText.implicitWidth + 28 * root.s; radius: height / 2
        color: pillMouse.containsMouse ? Qt.rgba(root.ink.r, root.ink.g, root.ink.b, 0.14) : Qt.rgba(root.ink.r, root.ink.g, root.ink.b, 0.07)
        Text { id: pillText; anchors.centerIn: parent; color: root.ink; font.family: root.font; font.pixelSize: 14 * root.s }
        MouseArea { id: pillMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
    }

    // ---- where each screen puts things (theme.conf layout=) ---------------------------------
    // The clock, the logo and the sign-in, for each layout: x is where it is anchored (its middle,
    // its left edge or its right edge, as `al` says) and y its top, in pixels of a 1920x1080 screen
    // scaled to this one. A sign-in y of -1 follows the logo.
    readonly property string layout: String(cfg("layout", ({ horizon: "stack", equinox: "split", basalt: "corner",
                                                            tide: "shore", dawn: "column" })[style] || "stack"))
    readonly property var lay: place(layout, width, height, s)
    function place(name, W, H, k) {
        const c = "c", l = "l", r = "r"
        const t = {
            stack:  { clock: [W / 2, 0.10 * H, c, 96, 20],     logo: [W / 2, 0.31 * H, c, 150, 66],          form: [W / 2, -1, c] },
            split:  { clock: [W / 4, 0.42 * H, c, 150, 26],    logo: [0.75 * W, 0.22 * H, c, 170, 66],       form: [0.75 * W, -1, c], avatar: true },
            corner: { clock: [96 * k, 80 * k, l, 168, 26],     logo: [W - 80 * k, 84 * k, r, 72, 44],        form: [96 * k, H - 300 * k, l] },
            shore:  { clock: [W - 96 * k, 72 * k, r, 110, 22], logo: [W / 2, 0.25 * H, c, 210, 92],         form: [W / 2, 0.57 * H, c], avatar: true },
            column: { clock: [0.12 * W, 0.20 * H, l, 120, 24], logo: [0.12 * W, 0.44 * H, l, 150, 72],      form: [0.12 * W, -1, l], rings: [0.70 * W, 0.5 * H] },
            stage:  { clock: [W / 2, 0.07 * H, c, 56, 18],     logo: [W / 2, 0.33 * H, c, 230, 132],         form: [W / 2, 0.66 * H, c] },
            duo:    { clock: [0.32 * W, 0.17 * H, c, 84, 20],  logo: [0.32 * W, 0.45 * H, c, 210, 90],      form: [0.70 * W, 0.40 * H, c], avatar: true },
            focus:  { clock: [W / 2, 0.74 * H, c, 64, 18],     logo: [W / 2, 0.27 * H, c, 170, 80],          form: [W / 2, -1, c] },
            card:   { clock: [W - 96 * k, 80 * k, r, 140, 24], logo: [0.08 * W + 48 * k, 0.5 * H - 190 * k, l, 120, 64], form: [0.08 * W + 48 * k, -1, l], card: true },
            sky:    { clock: [W / 2, 0.30 * H, c, 200, 26],    logo: [W / 2, 0.08 * H, c, 90, 48],           form: [W / 2, 0.68 * H, c] }
        }
        return t[name] || t.stack
    }
    // the left edge of something `w` wide, anchored at x as `al` says
    function ax(x, al, w) { return al === "c" ? x - w / 2 : al === "r" ? x - w : x }
    readonly property Item logoItem: logo === "ae" ? mark : wordmark
    readonly property real logoCx: logoItem.x + logoItem.width / 2
    readonly property real logoCy: logoItem.y + logoItem.height / 2

    // the big clock, where the layout puts it
    Column {
        id: clockBlock
        spacing: 4 * root.s
        x: root.ax(root.lay.clock[0], root.lay.clock[2], width)
        y: root.lay.clock[1]
        Text {
            anchors.horizontalCenter: root.lay.clock[2] === "c" ? parent.horizontalCenter : undefined
            anchors.right: root.lay.clock[2] === "r" ? parent.right : undefined
            text: root.timeText; color: root.ink; font.family: root.font
            font.pixelSize: root.lay.clock[3] * root.s
        }
        Text {
            anchors.horizontalCenter: root.lay.clock[2] === "c" ? parent.horizontalCenter : undefined
            anchors.right: root.lay.clock[2] === "r" ? parent.right : undefined
            text: root.dateText; color: root.muted; font.family: root.font
            font.pixelSize: root.lay.clock[4] * root.s
            leftPadding: root.lay.clock[2] === "l" ? 6 * root.s : 0
            rightPadding: root.lay.clock[2] === "r" ? 6 * root.s : 0
        }
    }

    // Mosaic's glass card, behind the logo and the sign-in (layout=card)
    Rectangle {
        visible: !!root.lay.card
        x: root.logoItem.x - 48 * root.s; y: root.logoItem.y - 48 * root.s
        width: fieldHost.width + 96 * root.s
        height: fieldHost.y + fieldHost.height - root.logoItem.y + 96 * root.s
        radius: 26 * root.s
        color: Qt.rgba(root.surface.r, root.surface.g, root.surface.b, 0.82)
        border.width: 1; border.color: Qt.rgba(root.ink.r, root.ink.g, root.ink.b, 0.10)
    }

    // the mark: over the sign-in (centred styles), small in a corner (Basalt), on the day half (Equinox)
    // Orbit: dots circling the mark on three tilted paths
    Item {
        id: orbit
        visible: root.has("orbit") && root.logo === "ae"
        readonly property real cx: mark.x + mark.width / 2
        readonly property real cy: mark.y + mark.height / 2
        Repeater {
            model: 36
            delegate: Rectangle {
                required property int index
                readonly property int ring: index % 3
                readonly property real a: root.tau * (root.t * (4 + ring * 2) * (ring === 1 ? -1 : 1)) + Math.floor(index / 3) * root.tau / 12
                readonly property real rr: (140 + ring * 75) * root.s
                width: (4 + (2 - ring) * 1.5) * root.s; height: width; radius: width / 2
                color: ring === 1 ? root.warm : root.accent
                x: orbit.cx + Math.cos(a) * rr - width / 2
                y: orbit.cy + Math.sin(a) * rr * 0.32 - height / 2
                opacity: 0.35 + 0.45 * (Math.sin(a) + 1) / 2     // nearer dots, brighter
            }
        }
    }
    // Lumen: a halo spreading out from behind the mark, again and again
    Item {
        id: halo
        visible: root.moves("halo") && root.logo === "ae"
        Repeater {
            model: 3
            delegate: Rectangle {
                required property int index
                readonly property real ph: (root.t * 20 + index / 3) % 1
                readonly property real d: mark.width * (1.1 + ph * 1.2)
                x: mark.x + mark.width / 2 - d / 2; y: mark.y + mark.height / 2 - d / 2
                width: d; height: d; radius: d / 2
                color: "transparent"
                border.width: 2 * root.s; border.color: root.accent
                opacity: (1 - ph) * 0.55
            }
        }
    }
    Mark {
        id: mark
        visible: root.logo === "ae"
        width: root.lay.logo[3] * root.s
        height: implicitHeight
        lines: false
        color: root.ink
        // animate=mark: drawn in once (started when the screen loads), then a slow breath
        SequentialAnimation on scale {
            running: root.moves("mark"); loops: Animation.Infinite
            PauseAnimation { duration: 1800 }
            NumberAnimation { from: 1; to: 1.04; duration: 2600; easing.type: Easing.InOutSine }
            NumberAnimation { from: 1.04; to: 1; duration: 2600; easing.type: Easing.InOutSine }
        }
        x: root.ax(root.lay.logo[0], root.lay.logo[2], width)
        y: root.lay.logo[1]
    }

    // or the name, in the Aequalyn letters: where the mark would be, or alone in Basalt's corner
    // (animate=letters: the letters rise in one by one, then sway, each a moment after the last)
    Row {
        id: wordmark
        visible: root.logo === "aequalyn"
        spacing: 2 * root.s
        x: root.ax(root.lay.logo[0], root.lay.logo[2], width)
        y: root.lay.logo[1]
        property real intro: 1      // 0..1, how far the letters have come in (started when the screen loads)
        Repeater {
            model: "aequalyn".split("")
            delegate: Text {
                required property int index
                required property string modelData
                readonly property real p: Math.max(0, Math.min(1, (wordmark.intro * 1500 - index * 110) / 600))
                text: modelData
                color: root.ink
                font.family: root.font
                font.pixelSize: root.lay.logo[4] * root.s
                opacity: p
                transform: Translate {
                    y: (1 - p) * 26 * root.s
                       + (root.moves("letters") ? 3 * root.s * Math.sin(root.tau * root.t * 15 + index * 0.7) : 0)
                }
            }
        }
    }

    // the user: a round initial (Tide, Equinox), a name everywhere; a click on it changes user
    Column {
        id: who
        spacing: 12 * root.s
        x: root.ax(root.lay.form[0], root.lay.form[2], width)
        y: root.lay.form[1] >= 0 ? root.lay.form[1]
           : root.logoItem.y + root.logoItem.height + (orbit.visible ? 96 : halo.visible ? 110 : 30) * root.s
        Rectangle {
            visible: !!root.lay.avatar
            anchors.horizontalCenter: root.lay.form[2] === "c" ? parent.horizontalCenter : undefined
            width: 76 * root.s; height: width; radius: width / 2
            color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.18)
            border.width: 2; border.color: root.accent
            Text { anchors.centerIn: parent; text: root.userLabel.charAt(0).toUpperCase(); color: root.ink; font.family: root.font; font.pixelSize: 34 * root.s }
        }
        Text {
            anchors.horizontalCenter: root.lay.form[2] === "c" ? parent.horizontalCenter : undefined
            text: root.userLabel + (root.userCount > 1 ? "  ⇄" : "")
            color: root.ink; font.family: root.font; font.pixelSize: (root.style === "basalt" ? 30 : 24) * root.s
            MouseArea { anchors.fill: parent; cursorShape: root.userCount > 1 ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: root.nextUser() }
        }
    }

    // the password, under the user: one line, the arrow signs in, a wrong one shakes it
    Rectangle {
        id: fieldHost
        x: root.ax(root.lay.form[0], root.lay.form[2], width)
        y: who.y + who.height + 22 * root.s
        width: 340 * root.s; height: 52 * root.s
        radius: root.style === "basalt" ? 10 * root.s : height / 2
        color: Qt.rgba(root.surface.r, root.surface.g, root.surface.b, root.style === "dawn" ? 0.9 : 0.72)
        border.width: password.activeFocus ? 2 : 1
        border.color: root.failed ? "#e06c6c" : password.activeFocus ? root.accent : Qt.rgba(root.ink.r, root.ink.g, root.ink.b, 0.12)
        Behavior on border.color { ColorAnimation { duration: 150 } }
        transform: Translate { id: shakeX }
        TextInput {
            id: password
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left; anchors.leftMargin: 22 * root.s
            anchors.right: go.left; anchors.rightMargin: 10 * root.s
            echoMode: TextInput.Password; passwordCharacter: "\u25cf"
            color: root.ink; font.pixelSize: 18 * root.s; font.letterSpacing: 2
            clip: true; focus: true
            selectionColor: root.accent
            onAccepted: root.login()
            onTextChanged: if (text !== "") root.failed = false
            Keys.onEscapePressed: text = ""
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter; anchors.left: password.left
            visible: password.text === ""
            text: root.failed ? "Wrong password, try again" : "Password"
            color: root.failed ? "#e06c6c" : root.muted
            font.family: root.font; font.pixelSize: 16 * root.s
        }
        Rectangle {   // sign in
            id: go
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; anchors.rightMargin: 6 * root.s
            width: parent.height - 12 * root.s; height: width; radius: width / 2
            color: root.accent; opacity: password.text !== "" || root.busy ? 1 : 0.35
            Text { anchors.centerIn: parent; text: root.busy ? "\u2026" : "\u2192"; color: root.bg; font.pixelSize: 20 * root.s; font.bold: true }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.login() }
        }
    }
    SequentialAnimation {
        id: shake
        NumberAnimation { target: shakeX; property: "x"; to: -14; duration: 50 }
        NumberAnimation { target: shakeX; property: "x"; to: 14; duration: 70 }
        NumberAnimation { target: shakeX; property: "x"; to: -8; duration: 60 }
        NumberAnimation { target: shakeX; property: "x"; to: 0; duration: 50 }
    }
    Text {
        x: fieldHost.x; y: fieldHost.y + fieldHost.height + 12 * root.s
        width: fieldHost.width; horizontalAlignment: root.lay.form[2] === "c" ? Text.AlignHCenter : Text.AlignLeft
        visible: root.capsLock
        text: "Caps Lock is on"; color: root.warm; font.family: root.font; font.pixelSize: 14 * root.s
    }

    // the foot: the session (a click changes it), and suspend, restart, shut down
    Row {
        anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 32 * root.s
        spacing: 10 * root.s
        Pill { label: "Session: " + root.sessionName + (root.sessionCount > 1 ? "  ⇄" : ""); onClicked: root.nextSession() }
    }
    Row {
        anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 32 * root.s
        spacing: 10 * root.s
        Pill { label: "Suspend"; visible: typeof sddm !== "undefined" && sddm.canSuspend; onClicked: sddm.suspend() }
        Pill { label: "Restart"; onClicked: sddm.reboot() }
        Pill { label: "Shut down"; onClicked: sddm.powerOff() }
    }

    // the draw-in and the letters run once, from the start: started here, not bound (a binding
    // would be read again as the screen's clock ticks and put them back at the start)
    NumberAnimation { id: markIn; target: mark; property: "drawn"; from: 0; to: 1; duration: 1800; easing.type: Easing.InOutCubic }
    NumberAnimation { id: lettersIn; target: wordmark; property: "intro"; from: 0; to: 1; duration: 1500 }
    Component.onCompleted: {
        pickLastUser()
        password.forceActiveFocus()
        if (moves("mark")) { mark.drawn = 0; markIn.start() }
        if (moves("letters")) { wordmark.intro = 0; lettersIn.start() }
    }
}
