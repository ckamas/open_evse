# Standalone build for OpenEVSE (atmega328p) - no PlatformIO needed.
#   make                 build build/openevse_cck.hex   (CCK board, true-RMS voltmeter)
#   make VARIANT=stock   same but without OPENEVSE_CCK
#   make flash           upload with avrdude (stk500v2 on /dev/ttyACM0, as in platformio.ini [env:m328p_CCK])
#   make size | clean
# Needs: avr-gcc toolchain on PATH (or set AVR_BIN=/opt/toolchains/avr8-gnu-toolchain-linux_x86_64/bin/)
# and the Arduino AVR core:  git clone --depth 1 https://github.com/arduino/ArduinoCore-avr ~/local/ArduinoCore-avr

AVR_BIN  ?= /opt/toolchains/avr8-gnu-toolchain-linux_x86_64/bin/
ARDUINO  ?= $(HOME)/local/ArduinoCore-avr
VARIANT  ?= cck
VERSION  ?= 9.0.0
MCU      = atmega328p
F_CPU    = 16000000L
PORT     ?= /dev/ttyACM0
BAUD     ?= 6
BUILD    = build

CC  = $(AVR_BIN)avr-gcc
CXX = $(AVR_BIN)avr-g++
OBJCOPY = $(AVR_BIN)avr-objcopy
SIZE = $(AVR_BIN)avr-size

# same defines as [common] + [m328p] + [env:m328p_CCK] in platformio.ini / targets/m328p/platformio.ini
DEFS = -DPLATFORMIO=1 -DARDUINO=10819 -DARDUINO_ARCH_AVR -DAVR_OPENEVSE -DF_CPU=$(F_CPU) \
 -DWATCHDOG -DWATCHDOG_TIMEOUT_SEC=2 -DAMMETER -DRAPI -DRAPI_SERIAL -DRAPI_WF -DRAPI_BTN \
 -DMENNEKES_LOCK -DPP_AUTO_AMPACITY -DBOOTLOCK -DHEARTBEAT_SUPERVISION -DTEMPERATURE_THROTTLING \
 -DDEFAULT_SERVICE_LEVEL=2 -DDEFAULT_CURRENT_CAPACITY_L2=24 -DMAX_CURRENT_CAPACITY_L2=80 \
 -DOVERCURRENT_THRESHOLD=5 -DOVERCURRENT_TIMEOUT=10000UL -DPERIODIC_LCD_REFRESH_MS=120000UL \
 -DNO_GND_RECORD_DELAY=2000 -DTARGET_M328P -DOEV6 -DRAPI_SERIAL_PORT=Serial -DRELAY_PWM \
 -DSHOW_DISABLED_TESTS -DRELAY_ZC_SWITCH -DRGBLCD
ifeq ($(VARIANT),cck)
DEFS += -DOPENEVSE_CCK '-DVERSION="$(VERSION).CCK"'
else
DEFS += '-DVERSION="$(VERSION).stock"'
endif

INC = -Ifirmware/targets/m328p -Ifirmware/open_evse -I$(ARDUINO)/cores/arduino -I$(ARDUINO)/variants/standard -I$(ARDUINO)/libraries/Wire/src/utility
COMMON = -mmcu=$(MCU) -Os -Wall -ffunction-sections -fdata-sections -MMD $(DEFS) $(INC)
CFLAGS   = $(COMMON) -std=gnu11
CXXFLAGS = $(COMMON) -std=gnu++11 -fno-exceptions -fno-threadsafe-statics
LDFLAGS  = -mmcu=$(MCU) -Os -Wl,--gc-sections

APP_SRC  = $(wildcard firmware/open_evse/*.cpp) $(wildcard firmware/targets/m328p/*.cpp)
CORE_C   = $(wildcard $(ARDUINO)/cores/arduino/*.c)
CORE_CXX = $(wildcard $(ARDUINO)/cores/arduino/*.cpp)
CORE_S   = $(wildcard $(ARDUINO)/cores/arduino/*.S)
LIB_C    = $(ARDUINO)/libraries/Wire/src/utility/twi.c   # TWI driver used by firmware/targets/m328p/Wire.cpp

OBJ = $(patsubst %,$(BUILD)/app/%.o,$(APP_SRC)) \
      $(patsubst $(ARDUINO)/%,$(BUILD)/core/%.o,$(CORE_C) $(CORE_CXX) $(CORE_S) $(LIB_C))
TARGET = $(BUILD)/openevse_$(VARIANT)

export LC_ALL=C   # avr-as asserts on some locales

all: $(TARGET).hex size

$(TARGET).elf: $(OBJ)
	$(CXX) $(LDFLAGS) -o $@ $^ -lm

$(TARGET).hex: $(TARGET).elf
	$(OBJCOPY) -O ihex -R .eeprom $< $@

$(BUILD)/app/%.cpp.o $(BUILD)/core/%.cpp.o: %.cpp
	@mkdir -p $(dir $@)
	@echo "  $(notdir $<)"; $(CXX) $(CXXFLAGS) -c $< -o $@
$(BUILD)/core/%.cpp.o: $(ARDUINO)/%.cpp
	@mkdir -p $(dir $@)
	@echo "  $(notdir $<)"; $(CXX) $(CXXFLAGS) -c $< -o $@
$(BUILD)/core/%.c.o: $(ARDUINO)/%.c
	@mkdir -p $(dir $@)
	@echo "  $(notdir $<)"; $(CC) $(CFLAGS) -c $< -o $@
$(BUILD)/core/%.S.o: $(ARDUINO)/%.S
	@mkdir -p $(dir $@)
	@echo "  $(notdir $<)"; $(CC) $(CFLAGS) -x assembler-with-cpp -c $< -o $@

size: $(TARGET).elf
	$(SIZE) -C --mcu=$(MCU) $<

flash: $(TARGET).hex
	avrdude -p m328p -c stk500v2 -P $(PORT) -b $(BAUD) -U flash:w:$<:i

clean:
	rm -rf $(BUILD)

-include $(shell find $(BUILD) -name '*.d' 2>/dev/null)
.PHONY: all size flash clean
