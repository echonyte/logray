FASM ?= fasm
PYTHON ?= python3

.PHONY: all win64 lin64 tests deb clean

all: win64 lin64

win64:
	mkdir -p build
	$(FASM) src/build_tui_win64.asm build/logray.exe

lin64:
	mkdir -p build
	$(FASM) src/build_tui_lin64.asm build/logray

tests:
	mkdir -p build
	$(FASM) src/build_tests_lin64.asm build/logray_tests
	./build/logray_tests

deb: lin64
	$(PYTHON) scripts/build_deb.py

clean:
	rm -rf build
