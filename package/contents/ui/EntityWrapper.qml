import QtQuick
import QtQuick.Controls

import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg

MouseArea {
    id: control
    clip: true
    enabled: !!actions.length
    hoverEnabled: true
    property bool flat: true
    property bool showBackground: false
    property alias tooltipTitle: tooltip.mainText
    readonly property var actions: actionLoaders.filter(l => l.item)
    property alias content: socket.contentItem
    property alias background: socket.background
    property bool pending

    Kirigami.Theme.inherit: flat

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
                    opacity: model.active ? 0.5 : 0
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
        interval: Qt.styleHints.mouseDoubleClickInterval
        onTriggered: runAction(default_action)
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
            active: hasService(default_action)
            sourceComponent: Component {
                Connections {
                    readonly property string tip: `Click to ${format(default_action.service)}`
                    target: control
                    function onClicked() {
                        if (hasService(dclick_action)) clickTimer.restart()
                        else runAction(default_action)
                    }
                }
            }
        },
        Loader {
            active: hasService(dclick_action)
            sourceComponent: Component {
                Connections {
                    readonly property string tip: `Double click to ${format(dclick_action.service)}`
                    target: control
                    function onDoubleClicked() {
                        clickTimer.stop()
                        runAction(dclick_action)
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

                    Binding on position {
                        when: !scroller.holding
                        value: scroller.reportedPosition
                        restoreMode: Binding.RestoreNone
                    }

                    function clamp(v) {
                        return Math.max(0, Math.min(1, v))
                    }

                    function adjust(step) {
                        const next = clamp(position + step)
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
                            else if (scroller.mapper) scroller.adjust(delta / 3600)
                        }
                    }

                    Rectangle {
                        visible: control.showBackground && canAdjust && (model.active || scroller.holding)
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
