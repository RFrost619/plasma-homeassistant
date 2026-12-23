import { isActiveState } from "states.mjs"
import { resolveIcon } from "icons.mjs"

const ACTIONS = ['default_action', 'dclick_action', 'scroll_action', 'scroll_up_action', 'scroll_down_action']

export function EntityUpdate(config = {}, update = {}, entity = {}, options = {}) {
    this.attributes = Object.assign({}, entity.attributes, update.a)
    this.state = update.s || entity.state || ''
    this.icon = config.icon || this.attributes.icon
        || resolveIcon(config.domain, this.state, this.attributes, options.iconExists)
    this.active = isActiveState(config.domain, this.state)
    this.value = options.valueFormatter?.(this, config) ?? ''
}

export function Entity(config = {}, data = {}, options = {}) {
    Object.assign(this, new EntityUpdate(config, data, undefined, options))
    this.entity_id = config.entity_id
    this.name = config.name || this.attributes.friendly_name || ''
    this.attribute = config.attribute || ''
    for (const name of ACTIONS) {
        this[name] = withData(config[name], config[name + '_data'])
    }
    this.display = config.display ?? 1
    this.domain = config.domain || ''
}

export function ConfigEntity(config = {}) {
    Object.defineProperties(this, {
        entity_id: {
            enumerable: true,
            get: function() { return this[Symbol.for('entity_id')] },
            set: function(id) {
                this[Symbol.for('entity_id')] = id
                this[Symbol.for('domain')] = id.substring(0, id.indexOf('.'))
                ACTIONS.forEach(name => updateAction(this, name))
            }
        },
        domain: {
            enumerable: true,
            get: function() { return this[Symbol.for('domain')] }
        }
    });

    ACTIONS.forEach(name => addActionProperty(this, name))

    this.entity_id = config.entity_id || ''
    this.name = config.name
    this.icon = config.icon
    this.attribute = config.attribute
    this.extra_attributes = config.extra_attributes
    this.percent = config.percent
    this.display = config.display ?? 1
    for (const name of ACTIONS) {
        this[name] = config[name]
        this[name + '_data'] = config[name + '_data']
    }
    this.notify = config.notify
    this.value_number_precision = config.value_number_precision
}

function addActionProperty(o, name) {
    Object.defineProperty(o, name, {
        enumerable: true,
        get: function() { return o[Symbol.for(name)] },
        set: function(action) {
            o[Symbol.for(name)] = !action?.service ? null : {
                service: action.service,
                domain: action.domain || o.domain,
                target: action.target || { entity_id: o.entity_id },
                data_field: action.data_field
            }
        }
    })
}

function updateAction(o, name) {
    if (!o[name]) return
    if (o.domain !== o[name].domain) return o[name] = null
    o[name].target.entity_id = o.entity_id
}

function withData(action, data) {
    if (!action) return {}
    return data ? Object.assign({}, action, { data }) : action
}
