# CCK AC voltmeter (branch `cck-voltmeter-dev`, upstream `dev` D9.4.3)

Upstream OpenEVSE firmware plus support for the CCK-modified UL board, whose AC
voltage sense is a **sine riding on a DC bias** on **ADC3**.

## What changed vs. upstream

| | Upstream `OPENEVSE_2` | This branch (`-D OPENEVSE_CCK`) |
|---|---|---|
| Measurement | peak of ADC over 35 ms | **true RMS of the AC part** (bias cancels): `sqrt(mean(x²) − mean(x)²)` |
| Window | 35 ms (not a whole number of cycles) | **100 ms** = exactly 5 cycles @ 50 Hz, 6 cycles @ 60 Hz |
| When read | only if `Update()` reached the call (early returns skipped it) | **every state**, once per second (`VOLTMETER_UPDATE_MS`), at the top of `Update()` |
| ADC pin | ADC2 | ADC3 |
| Math | uint32 | integer only (no float on the AVR); result clamped at 0 |

ADC3 is the same pin (PC3) as upstream's front-panel button. The button code
only compiles with `BTN_MENU`, which this build does not define. **Do not enable
`BTN_MENU` on this board.**

The build extends `env:m328p_core_lcd` and uses about 95% of flash, so there is
little room to enable more features.

Conversion: `mV = rms_counts * scale + offset` where `scale` (uint16, mV per
RMS count) and `offset` (int32, mV) are stored in EEPROM and set with `$SM`.
Defaults in `open_evse.h` are 2778 / -5998 (from the earlier "sine 0.707"
calibration) and **are not verified: calibrate your board**.

The voltmeter blocks `Update()` for 100 ms once per second. If that is too
intrusive, tune `VOLTMETER_UPDATE_MS` (do not shorten `VOLTMETER_POLL_INTERVAL`
below a whole number of cycles for both 50 and 60 Hz).

## Build and flash

```
python3 -m venv ~/local/pio-venv && ~/local/pio-venv/bin/pip install platformio   # once
make            # -> .pio/build/m328p_CCK/firmware.hex   (make VARIANT=stock for no CCK changes)
make flash      # avrdude stk500v2 on /dev/ttyACM0 (override: make flash PORT=/dev/ttyUSB0)
```

`pio run -e m328p_CCK -t upload` is equivalent.

## Calibration

You need: a **true-RMS** multimeter (or a known-good plug-in power meter), a way
to talk RAPI over the serial port (115200 baud, e.g. `minicom -D /dev/ttyACM0 -b 115200`
or via the WiFi module), and two different line voltages if you can get them.

RAPI notes: checksums are optional, so type commands as-is, e.g. `$GG` + Enter.
`$GG` replies `$OK <milliamps> <millivolts>`; `$GM` replies `$OK <scale> <offset>`.

### 1. Reset to a known conversion
A stored EEPROM value overrides the compiled defaults, so first make the
reading directly proportional to RMS counts:

```
$SM 1000 0
$GM          -> $OK 1000 0
```
Now `$GG` millivolts = RMS counts × 1000 (e.g. 42500 mV ⇒ 42.5 counts).
Quantization is 1/16 count, so expect steps of about 62 mV in this unscaled view.

### 2. Take point 1
With the EVSE idle (the voltage is read in every state) and the line steady:
- Measure the line with the meter: `V1` (in mV, e.g. 118.4 V = 118400).
- Read `$GG` several times over ~10 s and average the millivolts field: `R1`.
- `c1 = R1 / 1000` (RMS counts).

### 3. Take point 2 (different voltage)
Repeat at a different line voltage (another outlet/circuit, a variac, or
L1 vs L2, e.g. ~120 V vs ~240 V). The further apart the two points, the better
the scale. Record `V2` and `c2 = R2 / 1000`.

### 4. Compute and store
```
scale  = (V2 - V1) / (c2 - c1)        # mV per RMS count, round to integer, must be 1..65535
offset = V1 - c1 * scale              # mV, may be negative
```
```
$SM <scale> <offset>
$GM          -> verify what you typed
```

Worked example (illustrative numbers only): `V1=110000, c1=40.0`,
`V2=125000, c2=46.0` ⇒ `scale = 15000/6 = 2500`, `offset = 110000 − 40×2500 = 10000`
⇒ `$SM 2500 10000`.

**Only one voltage available?** Assume the circuit is proportional (no offset):
`scale = V1 / c1`, `offset = 0`. This is less accurate, especially far from V1.

### 5. Verify
Read `$GG` at both voltages (and a third if possible). It should agree with the
meter to within about 1% (limited by 1/16-count resolution: roughly
`scale/16` mV, e.g. ~156 mV at scale 2500). If the error grows away from the
calibration points the front end is not linear; check the divider/bias
circuit before blaming the firmware.

### Troubleshooting
- **Reading is 0**: RMS counts × scale + offset went negative (clamped), or no
  AC signal. Check ADC3 wiring and bias. Check `$GM` for a stale offset.
- **Reading jumps around**: check the signal is clean and the bias is stable;
  noise on the ADC adds directly to RMS.
- **Auto L1/L2** (when `AUTOSVCLEVEL` is on): decides L2 above
  `L2_VOLTAGE_THRESHOLD` (150000 mV), so calibrate before relying on it.
- Calibration survives power cycles (EEPROM). To go back to the compiled
  defaults, run `$SM 65535 -1` and reboot: those are the "unset" EEPROM
  values (0xFFFF / 0xFFFFFFFF), which the boot code replaces with
  `DEFAULT_VOLT_SCALE_FACTOR` / `DEFAULT_VOLT_OFFSET`. Until the reboot the
  old values stay in use.
