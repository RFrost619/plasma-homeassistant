import QtQuick

import "./components"
import "./mdi"
import "../code/model.mjs" as Model
import "../code/formatter.mjs" as Formatter

BaseObject {
    property var items: []
    property string language
    readonly property bool initialized: items.length === itemModel.count
    readonly property ListModel itemModel: ListModel {}
    readonly property var getFieldScrollMapper: _.getFieldScrollMapper
    readonly property alias hasFullRepresenationItems: _.hasFullRepresenationItems

    onItemsChanged: fetchDataAndSubscribe()

    function setClient(client) {
        if (_.client) {
            _.unsubscribe()
            _.client.readyChanged.disconnect(fetchDataAndSubscribe)
        }
        _.client = client
        fetchDataAndSubscribe()
        _.client.readyChanged.connect(fetchDataAndSubscribe)
    }

    function fetchDataAndSubscribe() {
        if (!_.client?.ready) return
        fetchFieldsInfo()
        _.subscribe()
    }

    function fetchFieldsInfo() {
        if (!items.length) return
        _.client.getServices().then(_.initFields)
    }

    function getUsedEntityIds() {
        return Object.keys(_.itemIdxsByEntityId)
    }

    function getUsedDomains() {
        return Array.from(new Set(items.map(i => i.domain)))
    }

    function canScroll(action) {
        return _.fieldsReady && _.fields.has(_.fieldKey(action))
    }

    property int revision: 0
    readonly property alias fieldsReady: _.fieldsReady

    function getEntity(entityId) {
        const idx = _.itemIdxsByEntityId[entityId]?.[0]
        const item = idx === undefined ? null : itemModel.get(idx)
        if (!item) return null
        return {
            entity_id: item.entity_id,
            name: item.name,
            icon: item.icon,
            state: item.state,
            value: item.value,
            active: item.active,
            domain: item.domain,
            attributes: item.attributes
        }
    }

    function canToggle(domain) {
        const names = _.services ? _.services.getNames(domain) : []
        return names.includes('turn_on') && names.includes('turn_off')
    }

    function getControlFields(entityId) {
        const entity = getEntity(entityId)
        if (!entity || !_.services) return []
        const seen = {}
        const result = []
        for (const name of _.services.getNames(entity.domain)) {
            if (name === 'toggle') continue
            const fields = _.services.getService(entity.domain, name).filterFields(f =>
                (f.isNumber() || f.isColor()) && f.isApplicableTo(entity) && f.hasCorrespondingAttribute(entity), true)
            for (const field of fields) {
                const attribute = field.overrides.attribute || field.name
                if (seen[attribute]) continue
                // Lights report null while off; elsewhere null means unused
                if (entity.domain !== 'light' && (entity.attributes[attribute] ?? null) === null) continue
                seen[attribute] = true
                const range = _.getRange(field, entity.attributes)
                result.push({
                    attribute: attribute,
                    dataField: field.name,
                    isColor: field.isColor(),
                    min: range.min,
                    max: range.max,
                    step: range.step,
                    snap: range.snap,
                    action: { domain: entity.domain, service: name, target: { entity_id: entityId } }
                })
            }
        }
        return result
    }

    QtObject {
        id: _
        readonly property var fields: new Map()
        property var translations
        readonly property bool hasFullRepresenationItems: items.some(e => e.display & DisplayFilterModel.Full)
        readonly property var itemIdxsByEntityId: items.reduce((o, { entity_id: e }, i) => (o[e] = o[e] || []).push(i) && o, {})
        readonly property var entityModelOptions: ({
            valueFormatter: getDisplayValue,
            iconExists: typeof Mdi.hasElement === 'function' ? name => Mdi.hasElement(name) : undefined
        })
        property Client client
        property var cancelSubscription
        property bool fieldsReady: false
        property var services: null

        readonly property var noValueStates: ({
            'unknown': i18nc('Entity state', 'unknown'),
            'unavailable': i18nc('Entity state', 'unavailable')
        })

        function filterRelevantTranslations(r) {
            const result = {};
            for (const k in r) {
                if (k.includes(".state.")) result[k] = r[k];
            }
            return result
        }

        function getTranslationKey(state, domain = "_", device_class = "_") {
            return `component.${domain}.entity_component.${device_class}.state.${state}`
        }

        function loadTranslations() {
            if (language === 'en') return Promise.resolve()
            return client.getTranslations(language, "entity_component", getUsedDomains()).then(({ resources }) => {
                translations = filterRelevantTranslations(resources)
            })
        }

        function getDisplayValue(entity, config = {}) {
            const extras = (config.extra_attributes || '').split(',')
                .map(a => Formatter.formatAttribute(a, entity.attributes[a], config.percent))
            return [getMainValue(entity, config), ...extras].filter(v => !!v).join(' · ')
        }

        function getMainValue({ attributes, state }, config) {
            const { attribute, domain, value_number_precision } = config
            if (attribute && attributes[attribute]) return Formatter.formatAttribute(attribute, attributes[attribute], config.percent)
            if (!state) return ''
            const unit = attributes.unit_of_measurement
            if (unit && !(state in noValueStates)) return Formatter.formatIfNumber(state, value_number_precision) + (unit === '%' ? unit : ' ' + unit)
            if (!translations) return state
            return translations[getTranslationKey(state, domain, attributes.device_class)]
                || translations[getTranslationKey(state, domain)]
                || noValueStates[state]
                || state
        }

        function subscribe() {
            unsubscribe()
            itemModel.clear()
            if (!items.length) return
            loadTranslations().then(() => {
                cancelSubscription = client.subscribeEntities(getUsedEntityIds(), processState)
            })
        }

        function unsubscribe() {
            cancelSubscription = typeof cancelSubscription === 'function' && cancelSubscription()
        }

        function updateState(state) {
            for (const id in state) {
                const itemIdxs = itemIdxsByEntityId[id]
                const change = state[id]['+']
                for (const itemIdx of itemIdxs) {
                    const config = items[itemIdx]
                    const item = itemModel.get(itemIdx)
                    const newItem = new Model.EntityUpdate(config, change, item, entityModelOptions)
                    const oldValue = item.value
                    itemModel.set(itemIdx, newItem)
                    if (config.notify && oldValue !== newItem.value) {
                        notifications.createNotification(item.name + " " + newItem.value)
                    }
                }
            }
        }

        function setState(state) {
            items.forEach((config, idx) => {
                const entityData = state[config.entity_id]
                if (!entityData && initialized) return
                itemModel.set(idx, new Model.Entity(config, entityData, entityModelOptions))
            })
        }

        function processState(event) {
            if (event.a) setState(event.a)
            if (event.c) updateState(event.c)
            revision++
        }

        function fieldKey(action) {
            return action.domain + action.service + action.data_field
        }

        function initFields(services) {
            fieldsReady = false
            _.services = services
            fields.clear()
            for (const { scroll_action: action } of items) {
                if (!action) continue
                const field = services.getService(action.domain, action.service)
                    .findField(f => f.name === action.data_field, true)
                if (field) fields.set(fieldKey(action), field)
            }
            fieldsReady = true
        }

        function getRange(field, attrs) {
            const number = field.selector?.number ?? {}
            // The selector may say "any", which leaves the value unrestricted
            const step = +(attrs[field.overrides.step] ?? number.step ?? 1) || 0
            const max = attrs['max_' + field.name] ?? attrs[field.overrides.max] ?? number.max ?? 1
            const min = attrs['min_' + field.name] ?? attrs[field.overrides.min] ?? number.min ?? 0
            return {
                max,
                min,
                step,
                snap: v => Math.max(min, Math.min(max, step > 0 ? +(Math.round(v / step) * step).toFixed(4) : v))
            }
        }

        function getFieldScrollMapper(action, attrs) {
            const field = fields.get(fieldKey(action))
            const { min, max, step, snap } = getRange(field, attrs)
            // A wheel notch moves about 1/30 of the range, but always whole steps
            const notch = (max - min) / 30
            const increment = step > 0 ? step : notch
            return {
                stepsPerNotch: step > 0 ? Math.max(1, Math.floor(notch / step)) : 1,
                stepBy: (value, steps) => snap(snap(value) + steps * increment),
                normalize: value => (value - min) / (max - min),
                denormalize: value => snap(value * (max - min) + min),
                attribute: field.overrides.attribute || field.name
            }
        }
    }
}
