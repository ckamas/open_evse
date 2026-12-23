# Thin wrapper around PlatformIO for the CCK board.
#   make                 build .pio/build/m328p_CCK/firmware.hex
#   make VARIANT=stock   build upstream's m328p_core_lcd for comparison
#   make flash           upload the built hex with avrdude (stk500v2 on /dev/ttyACM0)
#   make clean
# Install PlatformIO once:
#   python3 -m venv ~/local/pio-venv && ~/local/pio-venv/bin/pip install platformio
# A plain avr-gcc build is not supported: without PlatformIO's gcc 7.3 and LTO
# the image does not fit the atmega328p.

PIO       ?= $(HOME)/local/pio-venv/bin/pio
VARIANT   ?= cck
ENV       := $(if $(filter stock,$(VARIANT)),m328p_core_lcd,m328p_CCK)
BUILD_DIR ?= .pio/build
PORT      ?= /dev/ttyACM0
BAUD      ?= 6
HEX        = $(BUILD_DIR)/$(ENV)/firmware.hex

export PLATFORMIO_BUILD_DIR = $(BUILD_DIR)

all:
	$(PIO) run -e $(ENV)

flash: all
	avrdude -p m328p -c stk500v2 -P $(PORT) -b $(BAUD) -U flash:w:$(HEX):i

clean:
	$(PIO) run -e $(ENV) -t clean

.PHONY: all flash clean
