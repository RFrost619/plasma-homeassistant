import QtQuick
import QtQuick.Layouts

import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

import "../code/formatter.mjs" as Formatter

ColumnLayout {
    id: controls
    required property string entityId
    signal closed()

    readonly property var entity: {
        store.revision // re-read after every state update
        return store.getEntity(entityId)
    }
    property var fields: []
    property string error: ""

    spacing: Kirigami.Units.smallSpacing

    function refresh() {
        fields = store.getControlFields(entityId)
    }

    function call(action, data) {
        ha.callService(action, data).then(
            () => controls.error = "",
            e => controls.error = e?.message || i18nc("@info", "Action failed"))
    }

    Component.onCompleted: refresh()

    Connections {
        target: store
        function onFieldsReadyChanged() {
            if (store.fieldsReady) controls.refresh()
        }
    }

    RowLayout {
        Layout.fillWidth: true
        PlasmaComponents3.ToolButton {
            icon.name: "go-previous"
            onClicked: controls.closed()
        }
        DynamicIcon {
            name: controls.entity?.icon ?? ""
            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
            Layout.preferredHeight: Kirigami.Units.iconSizes.medium
        }
        PlasmaComponents3.Label {
            text: controls.entity?.name ?? ""
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
        PlasmaComponents3.Label {
            text: controls.entity?.value ?? ""
            visible: !powerSwitch.visible
        }
        PlasmaComponents3.Switch {
            id: powerSwitch
            visible: store.fieldsReady && store.canToggle(controls.entity?.domain ?? "")
            checked: controls.entity?.active ?? false
            onToggled: controls.call({
                domain: controls.entity.domain,
                service: checked ? "turn_on" : "turn_off",
                target: { entity_id: controls.entityId }
            })
        }
    }

    Repeater {
        model: controls.fields
        delegate: Loader {
            required property var modelData
            readonly property var field: modelData
            Layout.fillWidth: true
            sourceComponent: field.isColor ? colorControl : sliderControl
        }
    }

    PlasmaComponents3.Label {
        visible: !controls.fields.length && !powerSwitch.visible
        text: i18nc("@info", "No adjustable settings")
    }

    PlasmaComponents3.Label {
        visible: !!text
        text: controls.error
        color: Kirigami.Theme.negativeTextColor
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }

    Item { Layout.fillHeight: true }

    Component {
        id: sliderControl
        ColumnLayout {
            spacing: 0
            RowLayout {
                PlasmaComponents3.Label {
                    text: field.attribute.replace(/_/g, " ")
                    Layout.fillWidth: true
                }
                PlasmaComponents3.Label {
                    text: Formatter.formatAttribute(field.attribute, field.snap(slider.value), true)
                }
            }
            PlasmaComponents3.Slider {
                id: slider
                property bool holding: false
                Layout.fillWidth: true
                from: field.min
                to: field.max
                // Only for coarse steps, fine ones would make the wheel too slow
                stepSize: field.step > (field.max - field.min) / 20 ? field.step : 0
                Binding on value {
                    when: !slider.holding && !slider.pressed
                    value: controls.entity?.attributes[field.attribute] ?? field.min
                    restoreMode: Binding.RestoreNone
                }
                onMoved: {
                    holding = true
                    sendTimer.restart()
                    holdTimer.restart()
                }
                Timer {
                    id: sendTimer
                    interval: 200
                    onTriggered: controls.call(field.action, { [field.dataField]: field.snap(slider.value) })
                }
                Timer {
                    id: holdTimer
                    interval: 5000
                    onTriggered: slider.holding = false
                }
            }
        }
    }

    // Hue runs left to right, saturation top to bottom
    Component {
        id: colorControl
        Rectangle {
            id: pad
            implicitHeight: Kirigami.Units.gridUnit * 5
            readonly property color current: {
                const c = controls.entity?.attributes[field.attribute]
                return c ? Qt.rgba(c[0] / 255, c[1] / 255, c[2] / 255, 1) : "white"
            }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#ff0000" }
                GradientStop { position: 0.167; color: "#ffff00" }
                GradientStop { position: 0.333; color: "#00ff00" }
                GradientStop { position: 0.5; color: "#00ffff" }
                GradientStop { position: 0.667; color: "#0000ff" }
                GradientStop { position: 0.833; color: "#ff00ff" }
                GradientStop { position: 1; color: "#ff0000" }
            }
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0; color: "#ffffffff" }
                    GradientStop { position: 1; color: "#00ffffff" }
                }
            }
            Rectangle {
                width: Kirigami.Units.gridUnit
                height: width
                radius: width / 2
                border.width: 2
                border.color: "black"
                color: picker.pressed ? picker.picked : pad.current
                x: (picker.pressed ? picker.hue : Math.max(0, pad.current.hsvHue)) * pad.width - width / 2
                y: (picker.pressed ? picker.saturation : pad.current.hsvSaturation) * pad.height - height / 2
            }
            MouseArea {
                id: picker
                anchors.fill: parent
                preventStealing: true
                readonly property real hue: Math.max(0, Math.min(1, mouseX / width))
                readonly property real saturation: Math.max(0, Math.min(1, mouseY / height))
                readonly property color picked: Qt.hsva(hue, saturation, 1, 1)
                onReleased: controls.call(field.action, {
                    [field.dataField]: [picked.r, picked.g, picked.b].map(v => Math.round(v * 255))
                })
            }
        }
    }
}
