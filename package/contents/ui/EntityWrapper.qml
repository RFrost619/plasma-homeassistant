import QtQuick
import QtQuick.Controls

import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg

MouseArea {
    id: control
    clip: true
    // Read from the config rather than from the loaded actions, so that it does not
    // change after creation and make the theme colors of the content switch twice
    enabled: [default_action, dclick_action, scroll_action, model.scroll_up_action, model.scroll_down_action].some(hasService)
    hoverEnabled: true
    property bool flat: true
    property bool showBackground: false
    property alias tooltipTitle: tooltip.mainText
    readonly property var actions: actionLoaders.filter(l => l.item)
    property alias content: socket.contentItem
    property alias background: socket.background
    property bool pending
    property bool secondClick: false

    Kirigami.Theme.inherit: flat
    onFlatChanged: Qt.callLater(refreshTheme)
    Component.onCompleted: refreshTheme()

    // When a theme stops inheriting, its colors stay unset (black) until something
    // like a window activation updates them. Changing the color set does it now.
    function refreshTheme() {
        if (flat) return
        Kirigami.Theme.colorSet = Kirigami.Theme.View
        Kirigami.Theme.colorSet = Kirigami.Theme.Window
    }

    onPressed: {
        secondClick = clickTimer.running
        clickTimer.stop()
    }

    Control {
        id: socket
        padding: Kirigami.Units.smallSpacing
        anchors.fill: control
        Binding on background {
            when: showBackground
            value: Item {
                height: control.height
                width: control.width

                KSvg.FrameSvgItem {
                    anchors.fill: parent
                    imagePath: "widgets/button"
                    prefix: ["toolbutton-normal", "normal"]
                    visible: !flat
                }

                KSvg.FrameSvgItem {
                    id: surfacePressed
                    anchors.fill: parent
                    imagePath: "widgets/button"
                    prefix: ["toolbutton-pressed", "pressed"]
                    opacity: model.active && !flat ? 0.5 : 0
                    Behavior on opacity {
                        enabled: Kirigami.Units.shortDuration > 0
                        NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutQuad }
                    }
                }

                KSvg.FrameSvgItem {
                    anchors.fill: parent
                    imagePath: "widgets/button"
                    prefix: ["toolbutton-hover", "normal"]
                    visible: control.hoverEnabled && control.containsMouse
                }
            }
        }
    }

    PlasmaCore.ToolTipArea {
        id: tooltip
        anchors.fill: parent
        subText: actions.map(c => c.item.tip).join("\n")
    }

    Timer {
        id: clickTimer
        interval: plasmoid.configuration.doubleClickInterval || Qt.styleHints.mouseDoubleClickInterval
        onTriggered: if (hasService(default_action)) runAction(default_action)
    }

    readonly property bool canAdjust: hasService(scroll_action) && store.canScroll(scroll_action)

    function hasService(action) {
        return !!action?.service
    }

    function format(underscoredText) {
        return underscoredText && underscoredText.replace(/_/g, ' ')
    }

    function callService(...args) {
        pending = true
        const reset = () => pending = false
        return ha.callService(...args).then(reset, reset)
    }

    function runAction(action) {
        if (action.service === 'show_controls') {
            root.openControls(model.entity_id)
        } else {
            callService(action, action.data)
        }
    }

    readonly property list<Loader> actionLoaders: [
        Loader {
            active: hasService(default_action) || hasService(dclick_action)
            sourceComponent: Component {
                Connections {
                    readonly property string tip: [
                        hasService(default_action) ? `Click to ${format(default_action.service)}` : '',
                        hasService(dclick_action) ? `Double click to ${format(dclick_action.service)}` : ''
                    ].filter(t => !!t).join("\n")
                    target: control
                    // Double clicks are detected here and not with onDoubleClicked, which
                    // ignores the configured delay and fires while the button is still down.
                    // Hiding the tile at that point keeps Plasma from seeing the release,
                    // so it takes the click for a long press and enters edit mode.
                    function onClicked() {
                        if (!hasService(dclick_action)) runAction(default_action)
                        else if (secondClick) runAction(dclick_action)
                        else clickTimer.restart()
                    }
                }
            }
        },
        Loader {
            active: canAdjust || hasService(model.scroll_up_action) || hasService(model.scroll_down_action)
            anchors.fill: parent
            parent: socket.background || socket
            sourceComponent: Component {
                Item {
                    id: scroller
                    readonly property string tip: [
                        hasService(model.scroll_up_action) ? `Scroll up to ${format(model.scroll_up_action.service)}` : '',
                        hasService(model.scroll_down_action) ? `Scroll down to ${format(model.scroll_down_action.service)}` : '',
                        canAdjust ? `Scroll to adjust ${format(scroll_action.data_field)}` : ''
                    ].filter(t => !!t).join("\n")

                    readonly property var mapper: canAdjust ? store.getFieldScrollMapper(scroll_action, attributes) : null
                    readonly property real reportedPosition: {
                        const value = mapper ? (attributes[mapper.attribute] ?? null) : null
                        return value === null ? 0 : clamp(mapper.normalize(value))
                    }
                    property real position
                    property bool holding: false
                    property bool inFlight: false
                    property bool resend: false
                    property real gestureDelta: 0
                    property bool gestureFired: false
                    property real pendingSteps: 0

                    Binding on position {
                        when: !scroller.holding
                        value: scroller.reportedPosition
                        restoreMode: Binding.RestoreNone
                    }

                    function clamp(v) {
                        return Math.max(0, Math.min(1, v))
                    }

                    // Moves in whole steps; smaller scroll movements add up
                    function adjust(delta) {
                        if (Math.sign(delta) !== Math.sign(pendingSteps)) pendingSteps = 0
                        pendingSteps += delta / 120 * mapper.stepsPerNotch
                        const steps = Math.trunc(pendingSteps)
                        if (!steps) return
                        pendingSteps -= steps
                        const next = clamp(mapper.normalize(mapper.stepBy(mapper.denormalize(position), steps)))
                        if (next === position) return
                        holding = true
                        position = next
                        holdTimer.stop()
                        sendTimer.restart()
                    }

                    // One call at a time; only the latest value is sent next
                    function send() {
                        if (inFlight) {
                            resend = true
                            return
                        }
                        if (!mapper) {
                            holding = false
                            return
                        }
                        inFlight = true
                        holdTimer.stop()
                        callService(scroll_action, { [scroll_action.data_field]: mapper.denormalize(position) }).then(() => {
                            inFlight = false
                            if (resend) {
                                resend = false
                                send()
                            } else {
                                holdTimer.restart()
                            }
                        })
                    }

                    // Runs once per scroll gesture, not once per wheel notch
                    function fireOnce(action, delta) {
                        if (!gestureTimer.running || Math.sign(delta) !== Math.sign(gestureDelta)) {
                            gestureDelta = 0
                            gestureFired = false
                        }
                        gestureDelta += delta
                        gestureTimer.restart()
                        if (gestureFired || Math.abs(gestureDelta) < 120) return
                        gestureFired = true
                        runAction(action)
                    }

                    Timer { id: sendTimer; interval: 150; onTriggered: scroller.send() }
                    Timer { id: holdTimer; interval: 5000; onTriggered: scroller.holding = false }
                    Timer { id: gestureTimer; interval: 400 }

                    WheelHandler {
                        acceptedDevices: PointerDevice.TouchPad | PointerDevice.Mouse
                        orientation: Qt.Vertical
                        onWheel: e => {
                            const delta = e.angleDelta.y
                            if (!delta || model.state === 'unavailable') return
                            const once = delta > 0 ? model.scroll_up_action : model.scroll_down_action
                            if (hasService(once)) scroller.fireOnce(once, delta)
                            else if (scroller.mapper) scroller.adjust(delta)
                        }
                    }

                    Rectangle {
                        visible: control.showBackground && canAdjust && (model.active && !control.flat || scroller.holding)
                        radius: 3
                        x: 1
                        y: 1
                        height: parent.height - 2 * y
                        width: scroller.position * (parent.width - 2 * x)
                        color: Kirigami.Theme.highlightColor
                        opacity: 0.6
                    }
                }
            }
        }
    ]
}
