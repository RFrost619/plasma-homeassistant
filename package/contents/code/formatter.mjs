const locale = Qt.locale()

export function formatIfNumber(value, precision) {
    if (!(precision >=0)) return value
    const n = +value
    return isNaN(n) ? value : n.toLocaleString(locale, "f", precision)
}

export function getDefaultPrecision(value, maxSignificantDigits = 3) {
    const dotIdx = value.indexOf(".")
    if (dotIdx === -1) return 0
    const fractionDigits = value.length - dotIdx - 1
    const integerDigits = dotIdx - value.startsWith("-")
    return Math.min(Math.max(maxSignificantDigits - integerDigits, 0), fractionDigits)
}

// The attribute value that corresponds to 100%
const PERCENT_SCALE = {
    brightness: 255,
    volume_level: 1,
    percentage: 100,
    current_position: 100,
    current_tilt_position: 100
}

export function formatAttribute(name, value, percent) {
    if (value === null || value === undefined || value === '') return ''
    const scale = PERCENT_SCALE[name]
    if (!percent || !scale || isNaN(+value)) return value + ''
    const result = Math.round(value / scale * 100)
    return (value > 0 ? Math.max(result, 1) : result) + '%'
}
