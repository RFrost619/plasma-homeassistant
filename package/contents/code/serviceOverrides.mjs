export const SERVICE_FIELDS_TO_ATTRIBUTES = Object.freeze({
  climate: {
    set_temperature: {
      temperature: {
        max: 'max_temp',
        min: 'min_temp'
      }
    }
  },
  cover: {
    set_cover_position: {
      position: {
        attribute: 'current_position'
      }
    },
    set_cover_tilt_position: {
      tilt_position: {
        attribute: 'current_tilt_position'
      }
    }
  },
  water_heater: {
    set_temperature: {
      temperature: {
        max: 'max_temp',
        min: 'min_temp'
      }
    }
  }
})
