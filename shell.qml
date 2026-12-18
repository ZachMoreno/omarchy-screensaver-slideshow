// Omarchy slideshow screensaver.
//
// Crossfades through the current theme's backgrounds with a slow zoom and pan,
// and shows a clock and the date in the theme's colors. Any key, click or real
// mouse movement closes it, and so does the screen locking.
//
// Launched by omarchy-screensaver-slideshow (~/.local/bin), which passes the
// image list, theme colors and font in environment variables.
// Run it by hand to preview: omarchy-screensaver-slideshow

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "file:///usr/share/omarchy/shell/plugins/panels/weather/Model.js" as WeatherModel

ShellRoot {
  id: root

  // ── Rice knobs ──────────────────────────────────────────────────────────
  property int slideSeconds: 12          // how long each background shows
  property int fadeMs: 2500               // crossfade length
  property real zoom: 1.12                // Ken Burns zoom at the end of a slide (1.0 = off)
  property bool shuffle: true             // random order instead of folder order
  property real dim: 0.25                 // darken the images (0 = none, 1 = black)

  property string clockFormat: "h:mm"     // Qt format: "HH:mm" for 24-hour
  property bool showAmPm: true
  property bool showSeconds: true
  property bool showWeather: true
  property int weatherRefreshMinutes: 15
  property string dateFormat: "dddd, MMMM d"
  property int clockSize: 150             // px, scaled per screen height (1080p reference)
  property string clockCorner: "bottom-left"  // bottom-left, bottom-right, top-left, top-right, center
  property int margin: 90

  property bool showNotifications: true
  property bool showNotificationBody: true   // false = only app/title, for privacy
  property int maxNotifications: 4
  property int notificationLookbackMinutes: 10  // also show ones from just before you left
  property int cardWidth: 460               // px at 1080p

  property color clockColor: env("SS_FOREGROUND", "#ffffff")
  property color dateColor: env("SS_ACCENT", "#ffffff")
  property color mutedColor: env("SS_MUTED", "#aaaaaa")
  property color shadeColor: env("SS_BACKGROUND", "#000000")
  property string fontFamily: env("SS_FONT", "monospace")
  // ────────────────────────────────────────────────────────────────────────

  // Notifications: the shell keeps current ones in live.json and closed ones
  // in history.json. Show what arrived since shortly before the screensaver,
  // newest first, with repeats folded into one card with a count.
  readonly property string notifDir: Quickshell.env("HOME") + "/.local/state/omarchy/notifications/"
  readonly property real since: Number(env("SS_STARTED", String(Date.now() / 1000))) - notificationLookbackMinutes * 60
  FileView { id: liveFile; path: root.notifDir + "live.json"; watchChanges: true; onFileChanged: reload() }
  FileView { id: historyFile; path: root.notifDir + "history.json"; watchChanges: true; onFileChanged: reload() }

  function parse(fv) {
    try { const v = JSON.parse(fv.text()); return Array.isArray(v) ? v : [] } catch (e) { return [] }
  }
  property var notifications: {
    if (!showNotifications) return []
    const seen = {}, groups = []
    const all = parse(liveFile).concat(parse(historyFile))
      .filter(n => n && n.ts >= root.since && (n.summary || n.body))
      .sort((x, y) => y.ts - x.ts)
    for (const n of all) {
      if (seen["k" + n.key]) continue
      seen["k" + n.key] = true
      const id = (n.app || n.appIcon) + "|" + n.summary + "|" + n.body
      const g = groups.find(g => g.id === id)
      if (g) { g.count++; continue }
      groups.push({ id: id, count: 1, ts: n.ts, summary: n.summary || n.app, body: n.body || "",
                    glyph: n.glyph || "", icon: n.appIcon || "", urgent: n.urgency >= 2 })
    }
    return groups.slice(0, maxNotifications)
  }

  // Weather: same sources as the bar's weather widget. The place pinned in its
  // settings (~/.config/omarchy/weather.json), else auto-detected by
  // geo.omarchy.org, then current conditions from Open-Meteo.
  property var weather: null              // { icon, text }
  property var place: null
  readonly property string userAgent: "omarchy-shell (+https://github.com/omacom/omarchy)"
  FileView { id: weatherConfig; path: Quickshell.env("HOME") + "/.config/omarchy/weather.json"; printErrors: false }

  function describe(code) {
    const c = Number(code)
    if (c === 0) return "Clear"
    if (c === 1) return "Mostly clear"
    if (c === 2) return "Partly cloudy"
    if (c === 3) return "Cloudy"
    if (c === 45 || c === 48) return "Fog"
    if (c >= 51 && c <= 57) return "Drizzle"
    if ((c >= 61 && c <= 67) || (c >= 80 && c <= 82)) return "Rain"
    if ((c >= 71 && c <= 77) || c === 85 || c === 86) return "Snow"
    if (c >= 95) return "Thunderstorms"
    return ""
  }

  function refreshWeather() {
    if (!showWeather) return
    const configured = WeatherModel.parseLocationFile(weatherConfig.text())
    if (configured.latitude !== null) { place = configured; fetchForecast() }
    else geoProc.running = true
  }

  function fetchForecast() {
    if (!place || place.latitude === null || forecastProc.running) return
    const url = "https://api.open-meteo.com/v1/forecast?latitude=" + place.latitude + "&longitude=" + place.longitude
      + "&current=temperature_2m,weather_code,is_day&daily=temperature_2m_max,temperature_2m_min&forecast_days=1&timezone=auto"
    forecastProc.command = ["curl", "-fsS", "--max-time", "8", "-A", userAgent, url]
    forecastProc.running = true
  }

  Process {
    id: geoProc
    command: ["curl", "-fsS", "--max-time", "5", "https://geo.omarchy.org/"]
    stdout: StdioCollector {
      onStreamFinished: {
        const p = WeatherModel.parseLocationFile(text)
        if (p.latitude !== null) { root.place = p; root.fetchForecast() }
      }
    }
  }

  Process {
    id: forecastProc
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const r = JSON.parse(text)
          const cur = r.current
          const imperial = WeatherModel.shouldUseImperial("", Quickshell.env("LC_MEASUREMENT") || Quickshell.env("LANG"), root.place.country)
          const t = v => Math.round(imperial ? v * 9 / 5 + 32 : v) + "°"
          root.weather = {
            icon: WeatherModel.iconForOpenMeteoCode(cur.weather_code, Number(cur.is_day) === 0),
            text: t(cur.temperature_2m) + (imperial ? "F" : "C")
          }
        } catch (e) {}
      }
    }
  }

  Timer {
    interval: root.weatherRefreshMinutes * 60000
    running: root.showWeather
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refreshWeather()
  }

  function ago(ts) {
    const m = Math.floor((now.getTime() / 1000 - ts) / 60)
    if (m < 1) return "now"
    if (m < 60) return m + "m ago"
    return Qt.formatTime(new Date(ts * 1000), clockFormat + (showAmPm && !/H/.test(clockFormat) ? " AP" : ""))
  }

  function env(name, fallback) {
    const v = Quickshell.env(name)
    return v && v.length ? v : fallback
  }

  property var images: {
    const list = env("SS_IMAGES", "").split("\n").filter(p => p.length)
    if (shuffle) {
      for (let i = list.length - 1; i > 0; i--) {
        const j = Math.floor(Math.random() * (i + 1));
        [list[i], list[j]] = [list[j], list[i]]
      }
    }
    return list
  }
  property int index: 0
  property string current: images.length ? "file://" + images[0] : ""
  property date now: new Date()
  property bool armed: false              // ignore input right after launch

  Timer { interval: 1500; running: true; onTriggered: root.armed = true }
  Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }
  Timer {
    interval: root.slideSeconds * 1000
    running: root.images.length > 1
    repeat: true
    onTriggered: {
      root.index = (root.index + 1) % root.images.length
      root.current = "file://" + root.images[root.index]
    }
  }

  // Close when the screen locks (the lock screen also stops the stock saver).
  Process {
    id: lockCheck
    command: ["omarchy-shell", "lock", "isLocked"]
    stdout: StdioCollector { onStreamFinished: if (text.trim() === "true") Qt.quit() }
  }
  Timer { interval: 2000; running: true; repeat: true; onTriggered: lockCheck.running = true }

  function dismiss() { if (armed) Qt.quit() }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: win
      required property var modelData
      screen: modelData
      color: "black"
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "omarchy-screensaver-slideshow"
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      readonly property real s: height / 1080

      // Two layers take turns: the new image loads into the hidden one and
      // fades in over the other.
      property bool aOnTop: false
      property string pending: root.current
      onPendingChanged: {
        const next = aOnTop ? b : a
        next.source = pending
      }
      Component.onCompleted: { a.source = root.current; a.opacity = 1; aOnTop = true; a.drift() }
      Connections {
        target: root
        function onCurrentChanged() { win.pending = root.current }
      }

      component Slide: Image {
        id: img
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        sourceSize.width: win.modelData.width * root.zoom
        sourceSize.height: win.modelData.height * root.zoom
        opacity: 0
        Behavior on opacity { NumberAnimation { duration: root.fadeMs; easing.type: Easing.InOutQuad } }
        transform: Scale {
          id: sc
          origin.x: img.width * img.ox
          origin.y: img.height * img.oy
          xScale: img.zoomNow
          yScale: img.zoomNow
        }
        property real ox: 0.5
        property real oy: 0.5
        property real zoomNow: 1.0
        NumberAnimation on zoomNow {
          id: kb
          running: false
          from: 1.0; to: root.zoom
          duration: root.slideSeconds * 1000 + root.fadeMs
          easing.type: Easing.InOutSine
        }
        function drift() {
          ox = 0.2 + Math.random() * 0.6
          oy = 0.2 + Math.random() * 0.6
          kb.restart()
        }
        onStatusChanged: {
          if (status !== Image.Ready || opacity > 0 || source == "") return
          const other = img === a ? b : a
          z = 1; other.z = 0
          drift()
          opacity = 1
          other.opacity = 0
          win.aOnTop = (img === a)
        }
      }

      Slide { id: a }
      Slide { id: b }

      Rectangle { anchors.fill: parent; z: 2; color: "black"; opacity: root.dim }

      // Soft shade behind the clock so it reads on any image.
      Rectangle {
        z: 2
        anchors.fill: parent
        gradient: Gradient {
          orientation: Gradient.Vertical
          GradientStop { position: 0.0; color: root.clockCorner.startsWith("top") ? Qt.alpha(root.shadeColor, 0.55) : "transparent" }
          GradientStop { position: 0.5; color: "transparent" }
          GradientStop { position: 1.0; color: root.clockCorner.startsWith("bottom") ? Qt.alpha(root.shadeColor, 0.55) : "transparent" }
        }
      }

      Column {
        id: clock
        z: 3
        spacing: 6 * win.s
        readonly property bool atRight: root.clockCorner.endsWith("right")
        readonly property bool centered: root.clockCorner === "center"

        anchors.margins: root.margin * win.s
        anchors.left: !atRight && !centered ? parent.left : undefined
        anchors.right: atRight ? parent.right : undefined
        anchors.top: root.clockCorner.startsWith("top") ? parent.top : undefined
        anchors.bottom: root.clockCorner.startsWith("bottom") ? parent.bottom : undefined
        anchors.centerIn: centered ? parent : undefined

        layer.enabled: true
        layer.effect: MultiEffect {
          shadowEnabled: true
          shadowColor: "#000000"
          shadowOpacity: 0.6
          shadowBlur: 0.8
          shadowVerticalOffset: 3
        }

        // Notification cards, stacked above the clock.
        Column {
          visible: root.notifications.length > 0
          anchors.right: clock.atRight ? parent.right : undefined
          anchors.horizontalCenter: clock.centered ? parent.horizontalCenter : undefined
          spacing: 10 * win.s
          bottomPadding: 28 * win.s

          Repeater {
            model: root.notifications
            Rectangle {
              id: card
              required property var modelData
              width: root.cardWidth * win.s
              height: cardRow.implicitHeight + 28 * win.s
              radius: 16 * win.s
              color: Qt.alpha(root.shadeColor, 0.62)
              border.width: 1
              border.color: Qt.alpha(modelData.urgent ? root.dateColor : root.clockColor, modelData.urgent ? 0.7 : 0.12)

              opacity: 0
              Component.onCompleted: opacity = 1
              Behavior on opacity { NumberAnimation { duration: 400 } }

              Row {
                id: cardRow
                x: 16 * win.s; y: 14 * win.s
                width: parent.width - 32 * win.s
                spacing: 14 * win.s

                Item {
                  width: 36 * win.s; height: 36 * win.s
                  Image {
                    id: appIcon
                    anchors.fill: parent
                    visible: !card.modelData.glyph && status === Image.Ready
                    source: card.modelData.icon ? Quickshell.iconPath(card.modelData.icon, true) : ""
                    sourceSize: Qt.size(width, height)
                  }
                  Text {
                    anchors.centerIn: parent
                    visible: !appIcon.visible
                    text: card.modelData.glyph || "󰂚"
                    color: root.dateColor
                    font.family: root.fontFamily
                    font.pixelSize: 26 * win.s
                  }
                }

                Column {
                  width: parent.width - 50 * win.s
                  spacing: 3 * win.s
                  Row {
                    width: parent.width
                    Text {
                      width: parent.width - when.width
                      text: card.modelData.summary + (card.modelData.count > 1 ? "  ×" + card.modelData.count : "")
                      color: root.clockColor
                      font.family: root.fontFamily
                      font.pixelSize: 19 * win.s
                      font.bold: true
                      elide: Text.ElideRight
                    }
                    Text {
                      id: when
                      text: root.ago(card.modelData.ts)
                      color: root.mutedColor
                      font.family: root.fontFamily
                      font.pixelSize: 15 * win.s
                    }
                  }
                  Text {
                    width: parent.width
                    visible: root.showNotificationBody && text.length > 0
                    text: card.modelData.body
                    textFormat: Text.PlainText
                    color: Qt.alpha(root.clockColor, 0.8)
                    font.family: root.fontFamily
                    font.pixelSize: 17 * win.s
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                  }
                }
              }
            }
          }
        }

        Row {
          anchors.right: clock.atRight ? parent.right : undefined
          anchors.horizontalCenter: clock.centered ? parent.horizontalCenter : undefined
          spacing: 14 * win.s
          Text {
            text: /H/.test(root.clockFormat) ? Qt.formatTime(root.now, root.clockFormat)
                  : Qt.formatTime(root.now, root.clockFormat + " AP").replace(/\s*[AaPp][Mm]$/, "")
            color: root.clockColor
            font.family: root.fontFamily
            font.pixelSize: root.clockSize * win.s
            font.weight: Font.Light
          }
          // Seconds above AM/PM, beside the big time.
          Column {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.clockSize * 0.2 * win.s
            spacing: 2 * win.s
            Text {
              visible: root.showSeconds
              text: Qt.formatTime(root.now, "ss")
              color: Qt.alpha(root.clockColor, 0.75)
              font.family: root.fontFamily
              font.pixelSize: root.clockSize * 0.3 * win.s
              font.weight: Font.Light
            }
            Text {
              visible: root.showAmPm && !/[H]/.test(root.clockFormat)
              text: Qt.formatTime(root.now, "AP")
              color: root.dateColor
              font.family: root.fontFamily
              font.pixelSize: root.clockSize * 0.24 * win.s
            }
          }
        }
        Text {
          anchors.right: clock.atRight ? parent.right : undefined
          anchors.horizontalCenter: clock.centered ? parent.horizontalCenter : undefined
          text: Qt.formatDate(root.now, root.dateFormat)
          color: root.dateColor
          font.family: root.fontFamily
          font.pixelSize: root.clockSize * 0.22 * win.s
          font.letterSpacing: 2 * win.s
        }
        Row {
          visible: root.showWeather && root.weather !== null
          anchors.right: clock.atRight ? parent.right : undefined
          anchors.horizontalCenter: clock.centered ? parent.horizontalCenter : undefined
          spacing: 12 * win.s
          topPadding: 4 * win.s
          Text {
            text: root.weather ? root.weather.icon : ""
            color: root.dateColor
            font.family: root.fontFamily
            font.pixelSize: root.clockSize * 0.26 * win.s
            anchors.verticalCenter: parent.verticalCenter
          }
          Text {
            text: root.weather ? root.weather.text : ""
            color: Qt.alpha(root.clockColor, 0.9)
            font.family: root.fontFamily
            font.pixelSize: root.clockSize * 0.19 * win.s
            anchors.verticalCenter: parent.verticalCenter
          }
        }
      }

      // Input closes it: keys, clicks, scroll, and real mouse movement
      // (a few pixels of jitter right after launch is ignored).
      Item {
        anchors.fill: parent
        focus: true
        Keys.onPressed: root.dismiss()
      }
      MouseArea {
        z: 10
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.BlankCursor
        property point start: Qt.point(-1, -1)
        onPositionChanged: mouse => {
          if (start.x < 0) { start = Qt.point(mouse.x, mouse.y); return }
          if (Math.abs(mouse.x - start.x) + Math.abs(mouse.y - start.y) > 12) root.dismiss()
        }
        onPressed: root.dismiss()
        onWheel: root.dismiss()
      }
    }
  }
}
