import QtQml
import QtQuick
import QtQuick.Controls

import org.kde.kirigami as Kirigami

import "components"
import "../code/formatter.mjs" as Formatter
import "../code/attributesBlacklist.mjs" as Ab

Kirigami.FormLayout {
    property var item
    readonly property var source: item.entity_id && entities[item.entity_id] || {}
    readonly property list<string> itemServiceNames: services.getNames(item.domain)

    TextField {
        Kirigami.FormData.label: i18nc("@label:textbox", "Entity")
        text: item.entity_id
        onEditingFinished: {
            const changed = text !== item.entity_id
            item.entity_id = text
            const attributes = entities[text]?.attributes
            if (changed && attributes && !(item.attribute in attributes)) item.attribute = undefined
            itemChanged()
        }
        Autocompletion {
            model: Object.keys(entities).sort()
        }
    }

    RestorableComboBox {
        readonly property int steps: 7
        Kirigami.FormData.label: i18nc("@label:listbox number format", "Precision")
        visible: !isNaN(+source.state) && !attributeSelector.enabled
        model: [{
            text: i18nc("@item:inlistbox number format", "%1 (raw)", source.state),
            value: undefined
        }, ...Array.from({ length: steps }, (_, i) => ({
            text: Formatter.formatIfNumber(source.state, i),
            value: i
        }))]
        textRole: "text"
        valueRole: "value"
        onActivated: item.value_number_precision = currentValue
        initialValue: item.value_number_precision
        Component.onCompleted: parent.onSourceChanged.connect(() => visible && selectByValue(Formatter.getDefaultPrecision(source.state)))
    }

    CheckableFormControl {
        Kirigami.FormData.label: i18nc("@label", "Display attribute")
        visible: attributeSelector.model?.length > 0
        checked: attributeSelector.currentIndex >= 0
        onToggled: item.attribute = checked && attributeSelector.currentIndex >= 0 ? attributeSelector.currentText : undefined
        ComboBox {
            id: attributeSelector
            // Entities drop some attributes, e.g. while they are off, so the saved
            // one is always listed. Only the user may clear it.
            model: {
                const names = source.attributes ? Ab.filter(Object.keys(source.attributes)) : []
                if (item.attribute && !names.includes(item.attribute)) names.push(item.attribute)
                return names.sort()
            }
            onActivated: index => item.attribute = model[index]
            onModelChanged: restore()
            Component.onCompleted: restore()
            function restore() {
                currentIndex = item?.attribute ? indexOfValue(item.attribute) : -1
            }
        }
    }

    Button {
        id: extraButton
        Kirigami.FormData.label: i18nc("@label", "Also display")
        visible: attributeSelector.model?.length > 0
        property var selected: (item.extra_attributes || '').split(',').filter(a => !!a)
        text: selected.join(', ') || i18nc("@action:button no attributes", "None")
        onClicked: extraMenu.open()

        function toggleAttribute(name) {
            selected = selected.includes(name) ? selected.filter(a => a !== name) : [...selected, name]
            item.extra_attributes = selected.join(',')
        }

        Menu {
            id: extraMenu
            Instantiator {
                model: attributeSelector.model
                delegate: MenuItem {
                    required property string modelData
                    text: modelData
                    checkable: true
                    checked: extraButton.selected.includes(modelData)
                    onTriggered: extraButton.toggleAttribute(modelData)
                }
                onObjectAdded: (index, object) => extraMenu.insertItem(index, object)
                onObjectRemoved: (index, object) => extraMenu.removeItem(object)
            }
        }
    }

    CheckBox {
        Kirigami.FormData.label: i18nc("@label", "Show as percentage")
        text: i18nc("@option:check", "Brightness, volume, position")
        visible: extraButton.visible
        checked: !!item.percent
        onToggled: item.percent = checked
    }

    TextField {
        text: item.name || ''
        placeholderText: source.attributes?.friendly_name || ''
        onTextChanged: item.name = text
        Kirigami.FormData.label: i18nc("@label:textbox", "Name")
    }

    Row {
        Kirigami.FormData.label: i18nc("@label:textbox", "Icon")
        spacing: Kirigami.Units.smallSpacing
        TextField {
            id: iconName
            text: item.icon || ''
            placeholderText: source.attributes?.icon || 'mdi: | plasma:'
            onTextChanged: item.icon = text
        }
        DynamicIcon {
            name: iconName.text || iconName.placeholderText
            height: iconName.height
            width: height
        }
    }

    CheckBox {
        Kirigami.FormData.label: i18nc("@label", "Notify about changes")
        checked: !!item.notify
        onCheckedChanged: item.notify = checked
    }

    component ServiceSelector: CheckableFormControl {
        visible: !!serviceSelector.count
        checked: ~serviceSelector.currentIndex
        property alias service: serviceSelector.currentValue
        property alias initialValue: serviceSelector.initialValue
        property var serviceFilter
        property bool allowControls: false
        RestorableComboBox {
            id: serviceSelector
            model: {
                const names = serviceFilter ? itemServiceNames.filter(serviceFilter) : [...itemServiceNames]
                return allowControls && names.length ? ['show_controls', ...names] : names
            }
            onEnabledChanged: if (!enabled) currentIndex = -1
        }
    }

    component ActionDataField: TextField {
        property string dataKey
        placeholderText: '{"brightness_pct": 50}'
        text: item[dataKey] ? JSON.stringify(item[dataKey]) : ''
        color: parseActionData(text) === null ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
        onTextEdited: {
            const data = parseActionData(text)
            if (data !== null) item[dataKey] = data
        }
    }

    function assignAction(action, part) {
        item[action] = Object.assign({}, item[action], part)
    }

    ServiceSelector {
        id: clickSelector
        Kirigami.FormData.label: i18nc("@label", "Click action")
        allowControls: true
        initialValue: item.default_action?.service
        onServiceChanged: assignAction('default_action', { service })
    }

    ActionDataField {
        Kirigami.FormData.label: i18nc("@label:textbox", "Click data (JSON)")
        visible: !!clickSelector.service && clickSelector.service !== 'show_controls'
        dataKey: 'default_action_data'
    }

    ServiceSelector {
        id: dclickSelector
        Kirigami.FormData.label: i18nc("@label", "Double click action")
        allowControls: true
        initialValue: item.dclick_action?.service
        onServiceChanged: assignAction('dclick_action', { service })
    }

    ActionDataField {
        Kirigami.FormData.label: i18nc("@label:textbox", "Double click data (JSON)")
        visible: !!dclickSelector.service && dclickSelector.service !== 'show_controls'
        dataKey: 'dclick_action_data'
    }

    ServiceSelector {
        id: scrollActionSelector
        Kirigami.FormData.label: i18nc("@label", "Scroll to adjust")
        serviceFilter: k => getNumberFields(k).length
        initialValue: item.scroll_action?.service
        onServiceChanged: assignAction('scroll_action', { service })

        RestorableComboBox {
            model: getNumberFields(scrollActionSelector.service).map(e => e.name)
            onCurrentValueChanged: assignAction('scroll_action', { data_field: currentValue })
            initialValue: item.scroll_action?.data_field
            fallbackIndex: 0
        }
    }

    ServiceSelector {
        id: scrollUpSelector
        Kirigami.FormData.label: i18nc("@label", "Scroll up once")
        initialValue: item.scroll_up_action?.service
        onServiceChanged: assignAction('scroll_up_action', { service })
    }

    ActionDataField {
        Kirigami.FormData.label: i18nc("@label:textbox", "Scroll up data (JSON)")
        visible: !!scrollUpSelector.service
        dataKey: 'scroll_up_action_data'
    }

    ServiceSelector {
        id: scrollDownSelector
        Kirigami.FormData.label: i18nc("@label", "Scroll down once")
        initialValue: item.scroll_down_action?.service
        onServiceChanged: assignAction('scroll_down_action', { service })
    }

    ActionDataField {
        Kirigami.FormData.label: i18nc("@label:textbox", "Scroll down data (JSON)")
        visible: !!scrollDownSelector.service
        dataKey: 'scroll_down_action_data'
    }

    function getNumberFields(serviceName) {
        if (!serviceName) return []
        return services.getService(item.domain, serviceName)
            .filterFields(f => f.isNumber() && f.isApplicableTo(source) && f.hasCorrespondingAttribute(source), true)
    }

    // undefined = empty, null = invalid, object = valid
    function parseActionData(text) {
        if (!text.trim()) return undefined
        try {
            const data = JSON.parse(text)
            return data && typeof data === 'object' && !Array.isArray(data) ? data : null
        } catch (e) {
            return null
        }
    }
}
