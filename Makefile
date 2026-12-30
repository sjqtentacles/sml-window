# sml-window build  (IMPURE minifb desktop tool -- NOT a pure dual-compiler library)
#
#   make test        build + run the PURE test suite under MLton
#   make test-poly   build + run the PURE test suite under Poly/ML (5.9.2)
#   make test-shim   test the window shim against a fake minifb (MLton + cc, no display)
#   make all-tests   run the pure suite under both compilers (must agree)
#   make minifb      fetch + build the vendored minifb static lib (one-time)
#   make demo        build bin/demo (the real window; requires `make minifb` first)
#   make run         build + run the interactive demo window  (macOS, REQUIRES A DISPLAY)
#   make clean       remove build artifacts (keeps third_party/)
#   make distclean   also remove the built minifb
#
# The PURE halves (WinInput, TextEdit, Settings) are deterministic and dual-compiler.
# The window itself (src/window.sml + c/smlwin.c over minifb) is the one
# quarantined impure, compiler-specific (MLton _import) edge: `make test-shim`
# tests it against a fake minifb, and the real thing is smoke-tested by
# actually opening a window.

MLTON      ?= mlton
BIN        := bin
SRCDIR     := src
LIBDIR     := lib/github.com/sjqtentacles
TEST_MLB   := test/sources.mlb
DEMO_MLB   := examples/sources.mlb

# minifb: pinned, fetched + built into a static archive by `make minifb`.
MINIFB_REPO := https://github.com/emoon/minifb
MINIFB_REF  := master
MINIFB_DIR  := third_party/minifb
MINIFB_LIB  := $(MINIFB_DIR)/build/libminifb.a
MINIFB_INC  := $(MINIFB_DIR)/include

# macOS Cocoa/Metal backend frameworks that minifb links against, plus libc++
# (minifb's static archive contains a C++ translation unit, and MLton links
# with `cc`, not `c++`, so the C++ runtime must be requested explicitly).
MAC_FRAMEWORKS := -framework Cocoa -framework Metal -framework MetalKit -framework QuartzCore -lc++

PURE_SRCS  := $(wildcard $(SRCDIR)/wininput.* $(SRCDIR)/textedit.* $(SRCDIR)/settings.* $(SRCDIR)/deps.mlb) \
              $(wildcard $(LIBDIR)/*/*.sml $(LIBDIR)/*/*.sig $(LIBDIR)/*/*.mlb) \
              $(wildcard test/*.sml) $(TEST_MLB)

.PHONY: all test poly test-poly test-shim verify-identical all-tests minifb demo run clean distclean

all: test

# ---- pure, dual-compiler test suite -------------------------------------
$(BIN)/test-mlton: $(PURE_SRCS) | $(BIN)
	$(MLTON) -output $@ $(TEST_MLB)

test: $(BIN)/test-mlton
	$(BIN)/test-mlton

$(BIN)/test-poly: $(PURE_SRCS) tools/polybuild | $(BIN)
	sh tools/polybuild -o $@ $(TEST_MLB)

test-poly: $(BIN)/test-poly
	$(BIN)/test-poly

# ---- the window shim against a fake minifb (MLton-only, headless) --------
SHIM_SRCS := $(wildcard test/shim/*) c/smlwin.c $(SRCDIR)/window.sig $(SRCDIR)/window.sml

$(BIN)/test-shim: $(SHIM_SRCS) $(PURE_SRCS) | $(BIN)
	$(MLTON) -default-ann 'allowFFI true' -cc-opt '-Itest/shim' \
	  -output $@ test/shim/sources.mlb c/smlwin.c test/shim/minifb_fake.c

test-shim: $(BIN)/test-shim
	$(BIN)/test-shim

all-tests: test test-poly verify-identical

# ---- minifb (impure FFI dependency) -------------------------------------
# Builds minifb as a static library.  Run once; cached under third_party/.
minifb: $(MINIFB_LIB)

$(MINIFB_LIB):
	@if [ ! -d "$(MINIFB_DIR)" ]; then \
	  echo "cloning minifb ($(MINIFB_REF))..."; \
	  git clone --depth 1 --branch $(MINIFB_REF) $(MINIFB_REPO) $(MINIFB_DIR); \
	fi
	cd $(MINIFB_DIR) && cmake -S . -B build \
	  -DMINIFB_BUILD_EXAMPLES=OFF -DCMAKE_BUILD_TYPE=Release >/dev/null
	cd $(MINIFB_DIR) && cmake --build build --target minifb

# ---- the real window (impure, MLton-only) -------------------------------
$(BIN)/demo: $(MINIFB_LIB) $(PURE_SRCS) $(SRCDIR)/window.sig $(SRCDIR)/window.sml \
             c/smlwin.c examples/demo.sml $(DEMO_MLB) | $(BIN)
	$(MLTON) -default-ann 'allowFFI true' \
	  -cc-opt '-I$(MINIFB_INC)' \
	  -link-opt '$(MINIFB_LIB) $(MAC_FRAMEWORKS)' \
	  -output $@ $(DEMO_MLB) c/smlwin.c

demo: $(BIN)/demo

run: $(BIN)/demo
	./$(BIN)/demo

$(BIN):
	mkdir -p $(BIN)

clean:
	rm -rf $(BIN)

distclean: clean
	rm -rf third_party

# The dual-compiler contract: both suites must print byte-identical output.
# Recursive make -s captures the raw suite stdout regardless of poly strategy.
verify-identical:
	$(MAKE) -s test > $(BIN)/out-mlton.txt
	$(MAKE) -s test-poly > $(BIN)/out-poly.txt
	diff $(BIN)/out-mlton.txt $(BIN)/out-poly.txt
	@echo "byte-identical: OK"
