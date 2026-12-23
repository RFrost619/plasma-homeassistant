// State-aware default icons, used only when neither the widget config nor
// Home Assistant supplies one. A value is a name or a list of names; the
// first one that exists in the bundled MDI set wins.
const onOff = (on, off) => ({ on, off, _: off })

const DOMAIN_ICONS = Object.freeze({
    alarm_control_panel: {
        disarmed: ['shield-off', 'shield-outline'],
        armed_home: ['shield-home', 'shield'],
        armed_away: ['shield-lock', 'shield'],
        armed_night: ['shield-moon', 'shield'],
        armed_vacation: ['shield-airplane', 'shield'],
        armed_custom_bypass: 'shield',
        triggered: ['bell-ring', 'bell'],
        _: ['shield-outline', 'shield']
    },
    automation: onOff('robot', ['robot-off', 'robot']),
                                   binary_sensor: onOff('checkbox-marked-circle', 'radiobox-blank'),
                                   camera: { off: 'video-off', _: 'video' },
                                   climate: {
                                       heat: 'fire', cool: 'snowflake', dry: 'water-percent', fan_only: 'fan',
                                   heat_cool: ['thermostat-auto', 'thermostat'], auto: ['thermostat-auto', 'thermostat'],
                                   _: 'thermostat'
                                   },
                                   cover: {
                                       open: ['window-shutter-open', 'window-open'],
                                   opening: ['arrow-up-box', 'window-shutter-open'],
                                   closing: ['arrow-down-box', 'window-shutter'],
                                   closed: ['window-shutter', 'window-closed'],
                                   _: ['window-shutter', 'window-closed']
                                   },
                                   device_tracker: { home: 'account', not_home: ['account-arrow-right', 'account-outline'], _: 'account' },
                                   fan: onOff('fan', ['fan-off', 'fan']),
                                   humidifier: onOff('air-humidifier', ['air-humidifier-off', 'air-humidifier']),
                                   input_boolean: onOff('check-circle-outline', 'close-circle-outline'),
                                   light: onOff('lightbulb', ['lightbulb-outline', 'lightbulb-off']),
                                   lock: {
                                       locked: 'lock', unlocked: ['lock-open', 'lock-open-variant'], open: ['lock-open', 'lock-open-variant'],
                                   locking: ['lock-clock', 'lock'], unlocking: ['lock-clock', 'lock-open'], opening: ['lock-clock', 'lock-open'],
                                   jammed: ['lock-alert', 'lock'],
                                   _: 'lock'
                                   },
                                   media_player: { playing: 'play-circle', paused: 'pause-circle', off: ['cast-off', 'cast'], _: 'cast' },
                                   person: { home: 'account', not_home: ['account-arrow-right', 'account-outline'], _: 'account' },
                                   siren: onOff('bullhorn', ['bullhorn-outline', 'bullhorn']),
                                   sun: { above_horizon: 'white-balance-sunny', below_horizon: 'weather-night', _: 'white-balance-sunny' },
                                   switch: onOff('toggle-switch', ['toggle-switch-off', 'toggle-switch-off-outline']),
                                       timer: { active: 'timer', paused: ['timer-pause', 'timer-outline'], _: 'timer-outline' },
                                       update: onOff('package-up', 'package'),
                                   vacuum: { _: 'robot-vacuum' },
                                   valve: { open: ['valve-open', 'pipe-valve'], closed: ['valve-closed', 'pipe-valve'], _: ['valve', 'pipe-valve'] }
})

const DEVICE_CLASS_ICONS = Object.freeze({
    binary_sensor: {
        battery: onOff('battery-outline', 'battery'),
                                         connectivity: onOff('check-network-outline', 'close-network-outline'),
                                         door: onOff('door-open', 'door-closed'),
                                         garage_door: onOff('garage-open', 'garage'),
                                         light: onOff('brightness-7', 'brightness-5'),
                                         lock: onOff('lock-open', 'lock'),
                                         moisture: onOff('water', 'water-off'),
                                         motion: onOff(['motion-sensor', 'run'], ['motion-sensor-off', 'walk']),
                                         occupancy: onOff('home', 'home-outline'),
                                         opening: onOff('square-outline', 'square'),
                                         plug: onOff('power-plug', 'power-plug-off'),
                                         power: onOff('power-plug', 'power-plug-off'),
                                         presence: onOff('home', 'home-outline'),
                                         problem: onOff('alert-circle', 'check-circle'),
                                         safety: onOff('alert-circle', 'check-circle'),
                                         smoke: onOff(['smoke-detector-alert', 'smoke-detector'], 'smoke-detector'),
                                         window: onOff('window-open', 'window-closed')
    },
    cover: {
        blind: { open: 'blinds-open', closed: 'blinds', _: 'blinds' },
        shade: { open: 'blinds-open', closed: 'blinds', _: 'blinds' },
        door: { open: 'door-open', closed: 'door-closed', _: 'door-closed' },
        garage: { open: 'garage-open', closed: 'garage', _: 'garage' },
        gate: { open: 'gate-open', closed: 'gate', _: 'gate' },
        window: { open: 'window-open', closed: 'window-closed', _: 'window-closed' }
    }
})

export function resolveIcon(domain, state, attributes, exists) {
    const byClass = DEVICE_CLASS_ICONS[domain]?.[attributes?.device_class]
    const byDomain = DOMAIN_ICONS[domain]
    const names = [].concat(byClass?.[state] ?? [], byDomain?.[state] ?? [], byClass?._ ?? [], byDomain?._ ?? [])
    const name = exists ? names.find(n => exists(n)) : names[0]
    return name ? 'mdi:' + name : ''
}
