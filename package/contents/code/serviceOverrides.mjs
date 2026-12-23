export const SERVICE_FIELDS_TO_ATTRIBUTES = Object.freeze({
  climate: {
    set_temperature: {
      temperature: {
        max: 'max_temp',
        min: 'min_temp',
        step: 'target_temp_step'
      },
      target_temp_high: {
        max: 'max_temp',
        min: 'min_temp',
        step: 'target_temp_step'
      },
      target_temp_low: {
        max: 'max_temp',
        min: 'min_temp',
        step: 'target_temp_step'
      }
    },
    set_humidity: {
      humidity: {
        step: 'target_humidity_step'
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
  fan: {
    set_percentage: {
      percentage: {
        step: 'percentage_step'
      }
    },
    turn_on: {
      percentage: {
        step: 'percentage_step'
      }
    }
  },
  humidifier: {
    set_humidity: {
      humidity: {
        step: 'target_humidity_step'
      }
    }
  },
  water_heater: {
    set_temperature: {
      temperature: {
        max: 'max_temp',
        min: 'min_temp',
        step: 'target_temp_step'
      }
    }
  }
})
