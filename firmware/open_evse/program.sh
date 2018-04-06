set -x
avrdude -v -cstk500v1 -P/dev/ttyACM0 -b 19200 -pm328p -U lfuse:w:0xFF:m -U hfuse:w:0xDF:m -U efuse:w:0x05:m
avrdude -v -cstk500v1 -P/dev/ttyACM0 -b 19200 -pm328p -U flash:w:firmware.hex
set +x
