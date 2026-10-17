# Build des programmes Falcon / TT (.PRG) avec vasm (atari-port-kit)
# build/ : le programme principal et les donnees generees (data/) ; build/tests/ : variantes de
# test, prototypes, outils. Tous copies dans emu/hd/ (disque C: de Hatari, a plat : les
# programmes y lisent leurs .DAT).
VASM   := tools/bin/vasmm68k_mot
VFLAGS := -m68030 -Ftos -nosym -quiet -I src -I build/data
PY     := tools/venv/bin/python

# Programme principal (a remplacer par le jeu) et variantes de test (build/tests/)
JEU   := DEMO
TESTS := DEMOT BANCMEM RASTEST

all: build/$(JEU).PRG $(TESTS:%=build/tests/%.PRG)

build/%.PRG:
	@mkdir -p $(@D) emu/hd
	$(VASM) $(VFLAGS) $(OPTS) -o $@ $<
	cp $@ emu/hd/

# Une variante = le meme source avec d'autres options (-D...) : OPTS propre a la cible
DEMO_DEPS := src/demo.s src/falcon.i src/ikbd.i src/lzb.i build/data/demo.i
build/DEMO.PRG: $(DEMO_DEPS)
build/tests/DEMOT.PRG: OPTS := -DAUTOTEST=1
build/tests/DEMOT.PRG: $(DEMO_DEPS)

# Donnees : generees par Python (constantes partagees dans build/data/*.i), compressees par
# build/lzb, ecrites dans emu/hd/*.DAT
build/data/demo.i: tools-py/make_demo.py build/lzb
	$(PY) tools-py/make_demo.py

# Compresseur des .DAT (tools-c/lzb.c ; decompression : src/lzb.i)
build/lzb: tools-c/lzb.c
	@mkdir -p build
	cc -O2 -Wall -o $@ $<

# Outils de test sur vraie machine (docs/tests-materiel.md, sections M et R)
build/data/c2p8.i: tools-py/c2p_gen.py
	@mkdir -p build/data
	$(PY) tools-py/c2p_gen.py $@
build/tests/BANCMEM.PRG: src/outils/bancmem.s src/falcon.i build/data/c2p8.i
build/tests/RASTEST.PRG: src/outils/rastest.s src/falcon.i

# Programmes DSP56001 (a56) -> binaire pour Dsp_ExecProg + constantes (build/data/<nom>_dsp.i)
build/data/%.dsp: src/%.a56 tools-py/dsp.py
	@mkdir -p build/data
	$(PY) tools-py/dsp.py $< $@

clean:
	rm -rf build emu/hd/*.PRG emu/hd/*.DAT

.PHONY: all clean
