// Battery history for the Battery page in Settings: the battery level since the charger was
// unplugged, as a filled curve with an estimate to empty, and the use so far. Data from
// sfos-battery-history (a user service) in ~/.local/share/sfos-battery-history/battery.csv:
// epoch,percent,charge_uAh,current_uA,status.
import QtQuick 2.0
import Sailfish.Silica 1.0

Column {
    id: root

    readonly property bool finnish: Qt.locale().name.indexOf("fi") === 0
    readonly property string csvPath: StandardPaths.home + "/.local/share/sfos-battery-history/battery.csv"

    property var points: []        // [{t, pct, charge}] of the shown period
    property bool onBattery: false // the last row says Discharging
    property bool hasData: false
    property real startTime: 0
    property real endTime: 0
    property int startPct: 0
    property int endPct: 0
    property real usedMah: 0

    function tr(fi, en) { return finnish ? fi : en }

    // "2 d 8 h", "3 h 12 min", "25 min"
    function duration(seconds) {
        var m = Math.round(seconds / 60)
        var d = Math.floor(m / 1440)
        var h = Math.floor((m % 1440) / 60)
        m = m % 60
        if (d > 0) return "%1 d %2 h".arg(d).arg(h)
        if (h > 0) return "%1 h %2 min".arg(h).arg(m)
        return "%1 min".arg(m)
    }

    function clock(epoch) {
        return Qt.formatTime(new Date(epoch * 1000), "hh:mm")
    }

    function load() {
        var xhr = new XMLHttpRequest()
        xhr.onreadystatechange = function() {
            if (xhr.readyState === XMLHttpRequest.DONE)
                parse(xhr.responseText || "")
        }
        xhr.open("GET", "file://" + csvPath)
        xhr.send()
    }

    function parse(text) {
        var rows = []
        var lines = text.split("\n")
        for (var i = 0; i < lines.length; i++) {
            var f = lines[i].split(",")
            if (f.length < 5) continue
            rows.push({t: +f[0], pct: +f[1], charge: +f[2], status: f[4]})
        }
        if (rows.length === 0) { hasData = false; return }

        // The period: the last run of Discharging rows (now, or the latest one if charging).
        var last = rows.length - 1
        onBattery = rows[last].status === "Discharging"
        var end = last
        while (end >= 0 && rows[end].status !== "Discharging") end--
        if (end < 0) { hasData = false; return }
        var start = end
        while (start > 0 && rows[start - 1].status === "Discharging") start--

        var p = []
        for (var j = start; j <= end; j++) p.push(rows[j])
        points = p
        startTime = rows[start].t
        endTime = onBattery ? Date.now() / 1000 : rows[end].t
        startPct = rows[start].pct
        endPct = rows[end].pct
        usedMah = Math.max(0, (rows[start].charge - rows[end].charge) / 1000)
        hasData = true
        graph.requestPaint()
    }

    readonly property real hours: Math.max(0, endTime - startTime) / 3600
    readonly property int usedPct: Math.max(0, startPct - endPct)
    readonly property bool enoughData: hours >= 0.5 && usedPct > 0
    readonly property real pctPerHour: enoughData ? usedPct / hours : 0
    // The estimate: on battery now, and enough data for a rate.
    readonly property bool showEstimate: onBattery && enoughData
    readonly property real remainingSeconds: showEstimate ? endPct / pctPerHour * 3600 : 0
    // The time axis runs to the estimated empty time, or to the end of the period.
    readonly property real axisEnd: endTime + remainingSeconds

    Timer {
        interval: 60000
        repeat: true
        running: Qt.application.active
        triggeredOnStart: true
        onTriggered: root.load()
    }

    SectionHeader {
        text: root.onBattery ? tr("Laturista irrottamisen jälkeen", "Since unplugged")
                             : tr("Edellinen akkujakso", "Last time on battery")
    }

    Label {
        visible: !root.hasData
        x: Theme.horizontalPageMargin
        width: parent.width - 2 * Theme.horizontalPageMargin
        wrapMode: Text.Wrap
        color: Theme.secondaryHighlightColor
        text: tr("Tietoja kerätään. Käyrä näkyy, kun puhelin on ollut irti laturista.",
                 "Collecting data. The curve appears once the phone has been off the charger.")
    }

    // Summary lines above the chart.
    Column {
        visible: root.hasData
        x: Theme.horizontalPageMargin
        width: parent.width - 2 * Theme.horizontalPageMargin
        Label {
            width: parent.width
            wrapMode: Text.Wrap
            color: Theme.secondaryHighlightColor
            text: tr("Irrotettu laturista %1 %:ssa", "Unplugged at %1 %").arg(root.startPct)
        }
        Label {
            width: parent.width
            wrapMode: Text.Wrap
            color: Theme.secondaryHighlightColor
            text: root.onBattery
                  ? tr("klo %1, %2 sitten", "at %1, %2 ago").arg(root.clock(root.startTime)).arg(root.duration(root.endTime - root.startTime))
                  : "%1–%2 (%3)".arg(root.clock(root.startTime)).arg(root.clock(root.endTime)).arg(root.duration(root.endTime - root.startTime))
        }
    }

    Item { width: 1; height: Theme.paddingLarge * 2; visible: root.hasData }

    Item {
        id: chart
        visible: root.hasData
        x: Theme.horizontalPageMargin
        width: parent.width - 2 * Theme.horizontalPageMargin
        height: Theme.itemSizeHuge * 2

        // The plot area; the percent scale is on the right.
        readonly property real axisWidth: Theme.itemSizeSmall
        readonly property real plotWidth: width - axisWidth
        function px(t) {
            var span = Math.max(60, root.axisEnd - root.startTime)
            return (t - root.startTime) / span * plotWidth
        }
        function py(pct) { return height - pct / 100 * height }

        Canvas {
            id: graph
            width: chart.plotWidth
            height: chart.height

            onPaint: {
                var ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                var pts = root.points
                if (pts.length === 0) return
                var nowX = chart.px(root.endTime)
                var lastY = chart.py(pts[pts.length - 1].pct)

                // Grid: 100 % and 0 % solid, the start level dashed.
                ctx.lineWidth = 1
                ctx.strokeStyle = Theme.rgba(Theme.secondaryColor, 0.5)
                ctx.beginPath(); ctx.moveTo(0, 0.5); ctx.lineTo(width, 0.5); ctx.stroke()
                ctx.beginPath(); ctx.moveTo(0, height - 0.5); ctx.lineTo(width, height - 0.5); ctx.stroke()
                var dash = Theme.paddingSmall
                var sy = chart.py(root.startPct)
                ctx.beginPath()
                for (var dx = 0; dx < width; dx += 2 * dash) { ctx.moveTo(dx, sy); ctx.lineTo(Math.min(width, dx + dash), sy) }
                ctx.stroke()

                // The measured level, filled.
                ctx.fillStyle = Theme.rgba(Theme.highlightColor, 0.6)
                ctx.beginPath()
                ctx.moveTo(chart.px(pts[0].t), height)
                for (var i = 0; i < pts.length; i++) ctx.lineTo(chart.px(pts[i].t), chart.py(pts[i].pct))
                ctx.lineTo(nowX, lastY)
                ctx.lineTo(nowX, height)
                ctx.closePath()
                ctx.fill()

                if (!root.showEstimate) return

                // The estimate to empty: a faint area and a dotted line.
                var emptyX = chart.px(root.axisEnd)
                ctx.fillStyle = Theme.rgba(Theme.highlightColor, 0.2)
                ctx.beginPath()
                ctx.moveTo(nowX, height); ctx.lineTo(nowX, lastY); ctx.lineTo(emptyX, height)
                ctx.closePath()
                ctx.fill()

                ctx.fillStyle = Theme.highlightColor
                var steps = Math.max(1, Math.floor((emptyX - nowX) / (Theme.paddingSmall * 2)))
                var r = Theme.paddingSmall / 3
                for (var s = 1; s <= steps; s++) {
                    var f = s / steps
                    ctx.beginPath()
                    ctx.arc(nowX + f * (emptyX - nowX), lastY + f * (height - lastY), r, 0, 2 * Math.PI)
                    ctx.fill()
                }

                // The "now" line.
                ctx.strokeStyle = Theme.primaryColor
                ctx.lineWidth = 2
                ctx.beginPath(); ctx.moveTo(nowX, 0); ctx.lineTo(nowX, height); ctx.stroke()
            }
        }

        // Percent scale on the right.
        Label {
            x: chart.plotWidth + Theme.paddingSmall
            y: -height / 2
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.secondaryColor
            text: "100"
        }
        Label {
            x: chart.plotWidth + Theme.paddingSmall
            y: chart.py(root.startPct) - height / 2
            visible: root.startPct <= 92 && root.startPct >= 8
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.secondaryColor
            text: root.startPct
        }
        Label {
            x: chart.plotWidth + Theme.paddingSmall
            y: chart.height - height / 2
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.secondaryColor
            text: "0"
        }

        // The level now, in a bubble beside the now point.
        Rectangle {
            id: bubble
            readonly property real nowX: chart.px(root.endTime)
            x: Math.min(chart.plotWidth - width, nowX + Theme.paddingSmall)
            y: Math.max(0, chart.py(root.endPct) - height - Theme.paddingSmall)
            width: bubbleLabel.width + 2 * Theme.paddingMedium
            height: bubbleLabel.height + Theme.paddingSmall
            radius: height / 2
            color: Theme.rgba(Theme.highlightBackgroundColor, 0.9)
            Label {
                id: bubbleLabel
                anchors.centerIn: parent
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.primaryColor
                text: root.endPct + " %"
            }
        }

        // Time labels under the chart.
        Label {
            anchors { left: parent.left; top: parent.bottom; topMargin: Theme.paddingSmall }
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.secondaryColor
            text: root.clock(root.startTime)
        }
        Label {
            id: nowLabel
            x: Math.max(0, Math.min(chart.plotWidth - width, chart.px(root.endTime) - width / 2))
            anchors { top: parent.bottom; topMargin: Theme.paddingSmall }
            // Hidden if it would cover the "left" label; the white line still shows now.
            visible: root.showEstimate && x + width + Theme.paddingMedium <= endLabel.x
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.primaryColor
            text: tr("nyt", "now")
        }
        Label {
            id: endLabel
            x: chart.plotWidth - width
            anchors { top: parent.bottom; topMargin: Theme.paddingSmall }
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.secondaryColor
            text: root.showEstimate ? tr("%1 jäljellä", "%1 left").arg(root.duration(root.remainingSeconds))
                                    : (root.onBattery ? tr("nyt", "now") : root.clock(root.endTime))
        }
    }

    Item { width: 1; height: Theme.paddingLarge * 2; visible: root.hasData }

    // Legend.
    Column {
        visible: root.showEstimate
        x: Theme.horizontalPageMargin
        width: parent.width - 2 * Theme.horizontalPageMargin
        spacing: Theme.paddingSmall
        Repeater {
            model: [
                { alpha: 0.6, text: root.tr("Akun varaustaso", "Battery level") },
                { alpha: 0.2, text: root.tr("Arvio nykyisellä kulutuksella", "Estimate at the current use") }
            ]
            Row {
                spacing: Theme.paddingMedium
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.paddingMedium; height: width; radius: width / 2
                    color: Theme.rgba(Theme.highlightColor, modelData.alpha)
                }
                Label {
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.secondaryColor
                    text: modelData.text
                }
            }
        }
    }

    Item { width: 1; height: Theme.paddingMedium; visible: root.showEstimate }

    DetailItem {
        visible: root.hasData
        label: tr("Käytetty", "Used")
        value: "%1 % (%2 mAh)".arg(root.usedPct).arg(Math.round(root.usedMah))
    }
    DetailItem {
        visible: root.hasData
        label: tr("Keskikulutus", "Average use")
        value: root.enoughData ? "%1 %/h (%2 mA)".arg(Number(root.pctPerHour).toLocaleString(Qt.locale(), "f", 1)).arg(Math.round(root.usedMah / root.hours))
                               : tr("vielä liian vähän tietoa", "not enough data yet")
    }
}
