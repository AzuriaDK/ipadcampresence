#!/var/jb/bin/sh
# Pushes battery %, temperature, charging/plug status, CPU load, and overheat state
# from a jailbroken (rootless) iPad to Home Assistant's REST API.
# Requires: curl (install via Sileo / apt-get install curl)

export PATH=/var/jb/usr/bin:/var/jb/bin:/var/jb/usr/sbin:/var/jb/sbin:/usr/sbin:/usr/bin:/sbin:/bin

CONF="/var/jb/etc/ha-telemetry.conf"
[ -f "$CONF" ] || exit 1
. "$CONF"

ENTITY_PREFIX="${ENTITY_PREFIX:-ipad_mini_4}"
FRIENDLY_PREFIX="${FRIENDLY_PREFIX:-iPad}"

# Overheat failsafe threshold in centi-degrees C (4800 = 48.0 C).
# Requires 2 consecutive readings >= threshold before forcing shutdown.
OVERHEAT_THRESHOLD_RAW=4800
OVERHEAT_THRESHOLD_C="48.0"
OVERHEAT_COUNT_FILE="/var/tmp/ha_overheat_count"

IOREG=$(/usr/sbin/ioreg -rc IOPMPowerSource 2>/dev/null)

get_val() {
  printf '%s\n' "$IOREG" | grep -m1 "\"$1\" = " | sed 's/.*= //' | tr -d ' \r'
}

BAT_PCT=$(get_val "CurrentCapacity")
IS_CHG_RAW=$(get_val "IsCharging")
EXT_RAW=$(get_val "ExternalConnected")
TEMP_RAW=$(get_val "Temperature")
CYCLES=$(get_val "CycleCount")
RAW_CAP=$(get_val "AppleRawCurrentCapacity")
MAX_CAP=$(get_val "AppleRawMaxCapacity")
VOLT_MV=$(printf '%s\n' "$IOREG" | grep -m1 '"Voltage"=' | sed 's/.*"Voltage"=\([0-9]*\).*/\1/')

[ -n "$BAT_PCT" ] || exit 0
[ -n "$CYCLES" ] || CYCLES=0
[ -n "$RAW_CAP" ] || RAW_CAP=0
[ -n "$MAX_CAP" ] || MAX_CAP=0
[ -n "$VOLT_MV" ] || VOLT_MV=0
[ -n "$TEMP_RAW" ] || TEMP_RAW=0

if [ "$IS_CHG_RAW" = "Yes" ]; then
  IS_CHG_BOOL="true"; IS_CHG_STATE="on"
else
  IS_CHG_BOOL="false"; IS_CHG_STATE="off"
fi

if [ "$EXT_RAW" = "Yes" ]; then
  EXT_BOOL="true"; EXT_STATE="on"
else
  EXT_BOOL="false"; EXT_STATE="off"
fi

TEMP_INT=$((TEMP_RAW / 100))
TEMP_DEC=$(((TEMP_RAW % 100) / 10))
[ "$TEMP_DEC" -lt 0 ] && TEMP_DEC=$((-TEMP_DEC))
TEMP_C="${TEMP_INT}.${TEMP_DEC}"

LOAD_LINE=$(uptime | sed 's/.*load averages*: *//; s/,//g')
set -- $LOAD_LINE
LOAD_1="${1:-0.0}"
LOAD_5="${2:-0.0}"
LOAD_15="${3:-0.0}"

if ps ax | grep -v grep | grep -q "CamPresence.app/CamPresence"; then
  CAM_RUNNING="true"
else
  CAM_RUNNING="false"
fi

post_state() {
  ENTITY="$1"
  PAYLOAD="$2"
  curl -sS -m 5 -X POST \
    -H "Authorization: Bearer ${HA_TOKEN}" \
    -H "Content-Type: application/json" \
    -d "$PAYLOAD" \
    "${HA_URL}/api/states/${ENTITY}" >/dev/null 2>&1 || true
}

fire_event() {
  EVENT="$1"
  PAYLOAD="$2"
  curl -sS -m 5 -X POST \
    -H "Authorization: Bearer ${HA_TOKEN}" \
    -H "Content-Type: application/json" \
    -d "$PAYLOAD" \
    "${HA_URL}/api/events/${EVENT}" >/dev/null 2>&1 || true
}

post_state "sensor.${ENTITY_PREFIX}_battery" \
  "{\"state\":\"${BAT_PCT}\",\"attributes\":{\"unit_of_measurement\":\"%\",\"device_class\":\"battery\",\"state_class\":\"measurement\",\"friendly_name\":\"${FRIENDLY_PREFIX} Battery\",\"is_charging\":${IS_CHG_BOOL},\"external_connected\":${EXT_BOOL},\"temperature_c\":${TEMP_C},\"cycle_count\":${CYCLES},\"voltage_mv\":${VOLT_MV},\"raw_capacity_mah\":${RAW_CAP},\"max_capacity_mah\":${MAX_CAP}}}"

post_state "sensor.${ENTITY_PREFIX}_battery_temperature" \
  "{\"state\":\"${TEMP_C}\",\"attributes\":{\"unit_of_measurement\":\"°C\",\"device_class\":\"temperature\",\"state_class\":\"measurement\",\"friendly_name\":\"${FRIENDLY_PREFIX} Battery Temperature\"}}"

post_state "binary_sensor.${ENTITY_PREFIX}_charging" \
  "{\"state\":\"${IS_CHG_STATE}\",\"attributes\":{\"device_class\":\"battery_charging\",\"friendly_name\":\"${FRIENDLY_PREFIX} Charging\"}}"

post_state "binary_sensor.${ENTITY_PREFIX}_plugged_in" \
  "{\"state\":\"${EXT_STATE}\",\"attributes\":{\"device_class\":\"plug\",\"friendly_name\":\"${FRIENDLY_PREFIX} Plugged In\"}}"

post_state "sensor.${ENTITY_PREFIX}_cpu_load" \
  "{\"state\":\"${LOAD_1}\",\"attributes\":{\"state_class\":\"measurement\",\"friendly_name\":\"${FRIENDLY_PREFIX} CPU Load\",\"icon\":\"mdi:cpu-64-bit\",\"load_1m\":${LOAD_1},\"load_5m\":${LOAD_5},\"load_15m\":${LOAD_15},\"campresence_running\":${CAM_RUNNING}}}"

# Overheat protection: 2 consecutive readings >= 48.0 C -> alert HA + force shutdown
if [ "$TEMP_RAW" -ge "$OVERHEAT_THRESHOLD_RAW" ]; then
  PREV_HITS=0
  [ -f "$OVERHEAT_COUNT_FILE" ] && PREV_HITS=$(cat "$OVERHEAT_COUNT_FILE" 2>/dev/null || echo 0)
  HITS=$((PREV_HITS + 1))
  echo "$HITS" > "$OVERHEAT_COUNT_FILE"

  ACTION="warning_cut_power"
  [ "$HITS" -ge 2 ] && ACTION="force_shutdown"

  post_state "binary_sensor.${ENTITY_PREFIX}_overheat" \
    "{\"state\":\"on\",\"attributes\":{\"device_class\":\"heat\",\"friendly_name\":\"${FRIENDLY_PREFIX} Overheat\",\"temperature_c\":${TEMP_C},\"threshold_c\":${OVERHEAT_THRESHOLD_C},\"consecutive_hits\":${HITS},\"action\":\"${ACTION}\"}}"

  fire_event "${ENTITY_PREFIX}_overheat" \
    "{\"temperature_c\":${TEMP_C},\"battery_pct\":${BAT_PCT},\"consecutive_hits\":${HITS},\"action\":\"${ACTION}\"}"

  if [ "$HITS" -ge 2 ]; then
    sleep 2
    /var/jb/sbin/halt 2>/dev/null || /sbin/halt 2>/dev/null || /sbin/shutdown -h now 2>/dev/null || true
  fi
else
  echo "0" > "$OVERHEAT_COUNT_FILE"
  post_state "binary_sensor.${ENTITY_PREFIX}_overheat" \
    "{\"state\":\"off\",\"attributes\":{\"device_class\":\"heat\",\"friendly_name\":\"${FRIENDLY_PREFIX} Overheat\",\"temperature_c\":${TEMP_C},\"threshold_c\":${OVERHEAT_THRESHOLD_C},\"consecutive_hits\":0,\"action\":\"normal\"}}"
fi
