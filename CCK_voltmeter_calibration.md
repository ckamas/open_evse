# OpenEVSE CCK: voltmeter calibration record

Calibrated 2026-12-27, recalibrated 2026-12-28.

## Unit

| Item | Value |
|---|---|
| Firmware | 9.0.0.CCK, branch `cck-voltmeter-latest`, commit c04b540 (`openevse_cck_master.hex`) |
| Controller | ATmega328P; voltmeter on ADC3 (PC3, DIP pin 26) |
| Fuses | lfuse 0xFF, hfuse 0xDF, efuse 0xFD, lock 0xFF |
| WiFi module | http://openevse-624c.local |
| Sense circuit | VAC sense module replaced 2026-12-26, then the circuit was tweaked. ADC3 read 2.36 Vdc / 0.44 Vac before the tweak. |
| Source | current values: 245 V wall power, plus a 215 V point (source not recorded) |

## Result

    $SM 1930 4254

Conversion used by the firmware: `mV = counts x 1930 + 4254`, where counts is the
RMS of the AC part of the ADC signal.

## Calibration points (2026-12-28)

20 samples of `$GG` per point.

| Meter (V) | RMS counts | With current setting (V) | Error (V) |
|---|---|---|---|
| 215.0 | 109.20 | 214.99 (measured) | -0.01 |
| 245.0 | 124.74 | 245.00 (calculated) | 0.00 |

Two points define the line, so the errors above do not show linearity. Readings
outside 215-245 V are extrapolated. Single readings vary about 1 V around the
average.

## Superseded: variable-source calibration (2026-12-27)

`$SM 1847 4633`, not in use. On wall power it read 234.7 V at 245 V on the meter
(4.2 % low). The cause was not established.

| Meter (V) | RMS counts | With 1847/4633 (V) | Error (V) |
|---|---|---|---|
| 120.6 | 62.92 | 120.79 (measured) | +0.19 |
| 200.0 | 105.42 | 199.35 (calculated) | -0.65 |
| 240.0 | 127.43 | 239.99 (calculated) | -0.01 |
| 264.0 | 140.56 | 264.24 (calculated) | +0.24 |

## Redoing the calibration

RAPI over serial (115200 baud) or WiFi: `http://<unit>/r?json=1&rapi=$GG`
(needs the web login).

1. `$SM 1000 0`, so `$GG` millivolts = counts x 1000.
2. At each voltage, note the meter reading and average `$GG` (second number) over
   about 20 samples.
3. Least-squares fit of meter mV against counts: the slope is scale, the
   intercept is offset.
4. `$SM <scale> <offset>`, confirm with `$GM`, then compare `$GG` with the meter.

If the sense circuit or its gain is changed, all earlier points are void.

## Restoring settings after a reflash

A chip erase wipes EEPROM (EESAVE fuse is off). Send:

    $SM 1930 4254     voltmeter calibration
    $SC 40 M          maximum current (send first; settable only once by command)
    $SC 26            charging current

## Programmer notes

- Mega 2560 running ArduinoISP on /dev/ttyACM0: `-c stk500v1 -b 19200`, through
  `utils/cck_isp/ispbridge.py <port> <pty-link>`.
- `make flash` / PlatformIO upload use `stk500v2`, which only reaches the Mega's
  own bootloader.
- Do not use avrdude `-U eeprom:` with this programmer: addresses are mishandled
  and verify still passes. Use `utils/cck_isp/eeprom_read_bytewise.py` to read.
- Keep the programmer disconnected while the unit is on mains power.

## Not yet checked

- Readings below 215 V with the current setting.
- A charging session at 26 A (voltage reading with the relay closed).
