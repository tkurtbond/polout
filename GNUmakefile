# GNUmakefile - polout and poprg2lout, and their tests.
#
# A program is built from src/<program>.Mod, a module named as the
# command (polout, poprg2lout), all lower case; every other module in
# src/ starts with a capital and the prefix Lout, or Prg for poprg2lout's
# own (PLAN.md, decision 4). poc finds a program's modules from its
# imports. `make` builds each as build/bin/<program>, under -OC only
# (decision 5).
#
# `make test` builds each unit test, test/<Name>Test.Mod, runs it and
# compares its output with test/<Name>Test.expected and its standard
# error with test/<Name>Test.errors (empty if there is no such file);
# then it runs the case tests, test/cases/<name>/ (tools/runcases). None
# of it needs the reference.
#
# Two targets need the reference, lout 3.41 built from upstream's
# sources, in $(REFERENCE), and the same built with PDF compression, in
# $(REFERENCEZ) (decision 8): `make case NAME=<name>` makes a case's
# expected files with the reference (tools/mkcase), the compressing one
# if the case has a file "compressed", and `make compare`
# runs polout and the reference over test/corpus.txt, keeping what each
# wrote, and the differences, in $(BUILD)/compare (tools/compare).
# There are no defaults for them: give them on the command line or in
# local.mk, which is read if it is there and is not in the repository.
#
# `make install` puts the programs in $(BINDIR) and the library in
# $(LIBDIR), under $(PREFIX), ~/.local by default (decision 4), or
# under $(DESTDIR)$(PREFIX) for a package; `make uninstall` removes them.
# `make clean` removes build/.
#
# A release (AGENTS.md, "Making a release"): `make set-version NEW=x.y.z`
# writes the version into both programs and dates NEWS.md's "Unreleased"
# section; `make dist` writes
# $(BUILD)/dist/polout-<version>.tar.gz, HEAD's tracked files with
# COMMIT, the four manuals in PDF (make manuals), and SHA256SUMS, their
# sums; `make distcheck` makes it, then
# builds, tests, installs and uninstalls it unpacked; `make dist-sign`
# signs SHA256SUMS with gpg (GPG_KEY names a key other than the
# default) as SHA256SUMS.asc.
#
# `make manuals` sets lout's four manuals, manuals/ (upstream's doc/,
# decision 40), in PDF with build/bin's polout: $(BUILD)/manuals/
# lout-<name>.pdf, each with the runs its README asks for, in a copy of
# its directory, since a run writes beside its input. `make
# install-manuals` installs them in $(DOCDIR), $(PREFIX)/share/doc/polout,
# and `make uninstall` removes them; `make install` leaves them out.
#
# `make demo` makes docs/demo/demo.pdf, a demonstration of -8, OpenType
# fonts and PDF, with build/bin's polout (docs/demo/mkdemo), when it is
# older than polout, the library or the demonstration's sources. It
# needs the Noto fonts docs/demo/README.md lists, and python3.
#
# `make valgrind` runs the unit tests and every case under valgrind's
# memcheck, with test/poc-gc.supp: the cases through wrappers in
# $(BUILD)/vg/bin, which tools/runcases runs as it runs build/bin's, so
# their results are still compared, and a filter's poprg2lout is
# checked too. Each process writes its own log in $(BUILD)/vg/logs, and
# tools/vgcheck fails on any error, any block lost, any still-reachable
# block not the collector's, and any descriptor left open.
#
# The library is data/, upstream's lout.lib sources with the packages
# running poprg2lout (decision 12), installed as upstream's makefile does:
# include, data, font, maps and hyph copied, locale made empty (decision
# 10), and then polout's initializing run (-x), which writes the database
# indexes (.li) and the compiled hyphenation patterns (.lp). The run is
# told the library's parts with -I, -D, -F, -C and -H, so it works on the
# copy it is given, staged under DESTDIR or not.
#
# polout finds its library in a directory written into it, by the module
# LoutConfig that tools/mkconfig generates: $(BUILD)/gen's names the build
# tree's $(BUILD)/lib/polout, for build/bin and the tests;
# $(BUILD)/install/gen's names $(LIBDIR), and `make install` installs
# programs built with it, in $(BUILD)/install.
#
# The libraries polout uses (pounix, Ropes, pounicode, podatetime, polibz, pofonts) are found
# in $(POCLIBDIR), ~/.local/lib/poc by default, where their own makefiles
# install them. It does not follow PREFIX.

POC ?= poc
PREFIX ?= $(HOME)/.local
POCLIBDIR ?= $(HOME)/.local/lib/poc
BINDIR ?= $(PREFIX)/bin
LIBDIR ?= $(PREFIX)/lib/polout
DOCDIR ?= $(PREFIX)/share/doc/polout
BUILD := build
# where the references are, on this machine only (see `make compare` above)
-include local.mk
need = $(if $($(1)),,$(error $(1) is not set: see the top of GNUmakefile))
# A NEW that finds no memory stops the program with "heap exhausted"
# (trap 11): always, since poc 0.16.0, which removed -trap-heap-exhausted.
# -lto: inlining across modules, as poroff found worth having.
# -opt 2 on 32-bit x86, where poc's default is 0.
POCFLAGS ?= -OC -lto $(OPTFLAGS)
MACHINE := $(shell uname -m)
ifneq ($(filter i386 i486 i586 i686,$(MACHINE)),)
OPTFLAGS ?= -opt 2
endif

# An installed library on POC_LIBRARY_PATH would be taken in place of the
# one in $(POCLIBDIR).
unexport POC_LIBRARY_PATH

# Every test runs in the C locale, the reference's too, and with neither
# program's library variable set (PLAN.md, "Testing").
export LC_ALL := C
unexport LOUTLIB POLOUTLIB

SRCS := $(wildcard src/*.Mod src/*.c)
PROGRAMS := $(patsubst src/%.Mod,%,$(wildcard src/[a-z]*.Mod))
TESTS := $(patsubst test/%.Mod,%,$(wildcard test/*Test.Mod))
CASES := $(wildcard test/cases/*/args)
# The library's sources, and what upstream's install makes of them.
DATA := $(shell find data -type f)
LIBPARTS := include data font maps hyph

.PHONY: all lib test valgrind compare case polcase demo install uninstall clean FORCE \
  set-version dist distcheck dist-sign manuals install-manuals
.NOTPARALLEL:
.SECONDEXPANSION:

all: $(PROGRAMS:%=$(BUILD)/bin/%)

# what poc -version says, rewritten only when it changes, so that what is
# built depends on the compiler
POC_STAMP := $(BUILD)/poc-version

$(POC_STAMP): FORCE
	@mkdir -p $(BUILD)
	@$(POC) -version > $@.new
	@if cmp -s $@.new $@; then rm -f $@.new; else mv $@.new $@; fi

# LoutConfig for the build tree and for the installation, each rewritten
# only when what it says changes, so a program is rebuilt only then. The
# time it gives for -V's "This executable compiled:" is renewed when a
# source or the compiler changes, which is when the C's would be.
CONFIG := $(BUILD)/gen/LoutConfig.Mod
INSTALL_CONFIG := $(BUILD)/install/gen/LoutConfig.Mod
COMPILED := $(BUILD)/compiled

$(COMPILED): $(SRCS) $(POC_STAMP)
	@mkdir -p $(BUILD)
	@date '+%H:%M:%S %b %e %Y' > $@

$(CONFIG): $(COMPILED) FORCE
	@mkdir -p $(dir $@)
	@tools/mkconfig $(CURDIR)/$(BUILD)/lib/polout "$$(cat $(COMPILED))" > $@.new
	@if cmp -s $@.new $@; then rm -f $@.new; else mv $@.new $@; fi

$(INSTALL_CONFIG): $(COMPILED) FORCE
	@mkdir -p $(dir $@)
	@tools/mkconfig $(LIBDIR) "$$(cat $(COMPILED))" > $@.new
	@if cmp -s $@.new $@; then rm -f $@.new; else mv $@.new $@; fi

$(BUILD)/bin/%: src/%.Mod $(SRCS) $(CONFIG) $(POC_STAMP)
	mkdir -p $(BUILD)/obj $(BUILD)/bin
	$(POC) $(POCFLAGS) -library-path $(POCLIBDIR) -import-path src \
	  -import-path $(BUILD)/gen -output-dir $(BUILD)/obj -o $@ $<

$(BUILD)/install/bin/%: src/%.Mod $(SRCS) $(INSTALL_CONFIG) $(POC_STAMP)
	mkdir -p $(BUILD)/install/obj $(BUILD)/install/bin
	$(POC) $(POCFLAGS) -library-path $(POCLIBDIR) -import-path src \
	  -import-path $(BUILD)/install/gen -output-dir $(BUILD)/install/obj \
	  -o $@ $<

# $(call mklib,<polout>,<dir>) makes the library in <dir> from data/, as
# upstream's makefile installs lout.lib: the parts copied, files 644 and
# directories 755, locale empty, then the initializing run, which
# rewrites any indexes and patterns an earlier install left.
define mklib
install -d -m 755 $(2) $(2)/locale $(LIBPARTS:%=$(2)/%)
for p in $(LIBPARTS); do install -m 644 data/$$p/* $(2)/$$p || exit 1; done
$(1) -x -s -I $(2)/include -D $(2)/data -F $(2)/font -C $(2)/maps \
  -H $(2)/hyph $(2)/include/init
chmod 644 $(2)/data/* $(2)/hyph/*
endef

# The build tree's library, for the case tests.
LIB_STAMP := $(BUILD)/lib/polout.stamp

lib: $(LIB_STAMP)

$(LIB_STAMP): $(DATA) $(BUILD)/bin/polout
	rm -rf $(BUILD)/lib/polout
	$(call mklib,$(BUILD)/bin/polout,$(BUILD)/lib/polout)
	touch $@

test: $(TESTS:%=$(BUILD)/test/%.passed) $(if $(CASES),$(BUILD)/cases.passed)

$(BUILD)/test/%.passed: test/%.Mod test/%.expected $$(wildcard test/$$*.errors) \
  $(SRCS) $(CONFIG) $(POC_STAMP)
	mkdir -p $(BUILD)/test
	$(POC) $(POCFLAGS) -library-path $(POCLIBDIR) -import-path src \
	  -import-path $(BUILD)/gen -import-path test -output-dir $(BUILD)/test \
	  -o $(BUILD)/test/$* $<
	cd $(BUILD)/test && ./$* < /dev/null > $*.out 2> $*.err
	diff -u test/$*.expected $(BUILD)/test/$*.out
	diff -u $(or $(wildcard test/$*.errors),/dev/null) $(BUILD)/test/$*.err
	touch $@

# make splits a name with a space in it (eps-gz-space's "my pic.eps.gz"),
# so such a file stands only by its case's other files.
$(BUILD)/cases.passed: $(PROGRAMS:%=$(BUILD)/bin/%) $(LIB_STAMP) \
  $$(shell find test/cases -type f ! -name '* *') tools/runcases \
  tools/runcase tools/normalize
	tools/runcases $(BUILD)/bin $(BUILD)/cases
	touch $@

compare: $(PROGRAMS:%=$(BUILD)/bin/%) $(LIB_STAMP)
	$(call need,REFERENCE)$(call need,REFERENCEZ)
	tools/compare $(REFERENCE) $(REFERENCEZ) $(BUILD)/bin $(BUILD)/compare \
	  test/corpus.txt

VALGRIND ?= valgrind
VGFLAGS := --child-silent-after-fork=yes --leak-check=full --show-leak-kinds=all --track-fds=yes \
  --suppressions=$(CURDIR)/test/poc-gc.supp

# The programs in $(BUILD)/vg/bin are links to tools/vgrun, which runs
# the real one under valgrind, so that whatever runs them (runcase, a
# filter's sh -c) runs them under it.
valgrind: $(PROGRAMS:%=$(BUILD)/bin/%) $(LIB_STAMP) \
  $(TESTS:%=$(BUILD)/test/%.passed)
	rm -rf $(BUILD)/vg
	mkdir -p $(BUILD)/vg/bin $(BUILD)/vg/logs
	for p in $(PROGRAMS); do \
	  ln -s $(CURDIR)/tools/vgrun $(BUILD)/vg/bin/$$p || exit 1; \
	done
	cd $(BUILD)/test && for t in $(TESTS); do \
	  $(VALGRIND) $(VGFLAGS) --log-file=$(CURDIR)/$(BUILD)/vg/logs/$$t.%p.vg \
	    ./$$t < /dev/null > $$t.vg.out 2> $$t.vg.err && \
	  diff -u $(CURDIR)/test/$$t.expected $$t.vg.out || exit 1; \
	done
	VG_COMMAND='$(VALGRIND) $(VGFLAGS)' VG_BINDIR=$(CURDIR)/$(BUILD)/bin \
	  VG_LOGDIR=$(CURDIR)/$(BUILD)/vg/logs \
	  tools/runcases $(BUILD)/vg/bin $(BUILD)/vg/cases
	tools/vgcheck $(BUILD)/vg/logs

case:
	@if [ -z "$(NAME)" ]; then echo "usage: make case NAME=<name>" >&2; exit 2; fi
	$(call need,REFERENCE)$(call need,REFERENCEZ)
	@mkdir -p $(BUILD)/tmp
	TMPDIR=$(CURDIR)/$(BUILD)/tmp tools/mkcase \
	  $(if $(wildcard test/cases/$(NAME)/compressed),$(REFERENCEZ),$(REFERENCE)) \
	  test/cases/$(NAME)

# A case marked "differs" whose results the reference can't make
# (polout's own extensions, decision 19): made by polout, to be checked
# by hand before it is committed.
polcase: $(PROGRAMS:%=$(BUILD)/bin/%) $(LIB_STAMP)
	@if [ -z "$(NAME)" ]; then echo "usage: make polcase NAME=<name>" >&2; exit 2; fi
	@mkdir -p $(BUILD)/tmp
	TMPDIR=$(CURDIR)/$(BUILD)/tmp tools/mkpolcase $(BUILD)/bin test/cases/$(NAME)

DEMO := docs/demo
demo: $(DEMO)/demo.pdf

$(DEMO)/demo.pdf: $(BUILD)/bin/polout $(LIB_STAMP) $(DEMO)/demo.lout \
  $(DEMO)/myfonts.ld $(DEMO)/mkdemo $(DEMO)/ttcface
	@mkdir -p $(BUILD)/tmp
	TMPDIR=$(CURDIR)/$(BUILD)/tmp $(DEMO)/mkdemo $(BUILD)/bin/polout

# The manuals (decision 40): each run in a copy of its directory, with
# build/bin first on PATH for the User's Guide's poprg2lout filters, and
# with the runs each README asks for, the expert's guide 5, as in the
# corpus, since its 4th run still moves a cross reference. A manual whose
# runs fail (status other than 0) is not kept; its messages are in
# $(BUILD)/manuals/lout-<name>.err either way.
MANUALS := slides design expert user
MANUAL_RUNS_slides := 2
MANUAL_RUNS_design := 3
MANUAL_RUNS_expert := 5
MANUAL_RUNS_user := 5
MANUAL_PDFS := $(MANUALS:%=$(BUILD)/manuals/lout-%.pdf)

manuals: $(MANUAL_PDFS)

$(BUILD)/manuals/lout-%.pdf: $(PROGRAMS:%=$(BUILD)/bin/%) $(LIB_STAMP) \
  $$(shell find manuals/$$* -type f) manuals/README
	rm -rf $(BUILD)/manuals/$* $@
	mkdir -p $(BUILD)/manuals
	cp -R manuals/$* $(BUILD)/manuals/$*
	cd $(BUILD)/manuals/$* && PATH=$(CURDIR)/$(BUILD)/bin:$$PATH \
	  polout -PDF -r$(MANUAL_RUNS_$*) all > ../lout-$*.pdf.tmp 2> ../lout-$*.err || \
	  { cat ../lout-$*.err; rm -f ../lout-$*.pdf.tmp; exit 1; }
	mv $@.tmp $@
	rm -rf $(BUILD)/manuals/$*

install-manuals: $(MANUAL_PDFS)
	install -d $(DESTDIR)$(DOCDIR)
	install -m 644 $(MANUAL_PDFS) $(DESTDIR)$(DOCDIR)

install: $(PROGRAMS:%=$(BUILD)/install/bin/%)
	install -d $(DESTDIR)$(BINDIR)
	for p in $(PROGRAMS); do \
	  install -m 755 $(BUILD)/install/bin/$$p $(DESTDIR)$(BINDIR)/$$p || exit 1; \
	done
	$(call mklib,$(BUILD)/install/bin/polout,$(DESTDIR)$(LIBDIR))

# uninstall removes what install put in the library, with the indexes
# and patterns polout writes there (.li, .lp), and leaves anything else,
# and the directories holding it, in case LIBDIR was set to a directory
# not polout's alone.
uninstall:
	for p in $(PROGRAMS); do rm -f $(DESTDIR)$(BINDIR)/$$p; done
	cd data && for f in $(DATA:data/%=%); do rm -f $(DESTDIR)$(LIBDIR)/$$f; done
	rm -f $(DESTDIR)$(LIBDIR)/data/*.li $(DESTDIR)$(LIBDIR)/hyph/*.lp
	rm -f $(MANUALS:%=$(DESTDIR)$(DOCDIR)/lout-%.pdf)
	-rmdir $(LIBPARTS:%=$(DESTDIR)$(LIBDIR)/%) $(DESTDIR)$(LIBDIR)/locale \
	  $(DESTDIR)$(LIBDIR) $(DESTDIR)$(PREFIX)/lib $(DESTDIR)$(BINDIR) \
	  $(DESTDIR)$(DOCDIR) $(DESTDIR)$(PREFIX)/share/doc $(DESTDIR)$(PREFIX)/share \
	  $(DESTDIR)$(PREFIX)

clean:
	rm -rf $(BUILD)

# A release (AGENTS.md, "Making a release"). The version is polout's,
# in LoutCommand.Version; poprg2lout's must be the same, and make dist
# refuses it if not. A release's tarball is made from HEAD, never the
# working tree, so that it is what the tag names; the manuals' PDFs are
# made from the working tree, which dist has found the same as HEAD;
# SHA256SUMS holds the sums of all five, and make dist-sign signs that.
VERSION := $(shell sed -n 's/^ *Version\* *= *"polout Version \([^ ]*\) .*/\1/p' src/LoutCommand.Mod)
PRG_VERSION := $(shell sed -n 's/^ *version *= *"poprg2lout Version \([^ ]*\) .*/\1/p' src/poprg2lout.Mod)
DIST_NAME := polout-$(VERSION)
DIST_DIR := $(BUILD)/dist
DIST_TARBALL := $(DIST_DIR)/$(DIST_NAME).tar.gz
DISTCHECK_DIR := $(BUILD)/distcheck
# GNU coreutils' format, which FreeBSD's sha256sum and NetBSD's cksum -a sha256
# also check; a release is made on a machine that has sha256sum (Fedora)
SHA256 ?= sha256sum

# make set-version NEW=x.y.z: the version both programs say, and the
# version in the first line of the cases' database indexes written by
# polout, which a polout of another version would take as not its own
# and write again (db-index-no-newline, db-index-unknown-symbol)
DATE ?= $(shell date +%Y-%m-%d)
set-version:
	@case '$(NEW)' in [0-9]*.[0-9]*.[0-9]*) ;; *) echo "set-version: give NEW=x.y.z"; exit 1 ;; esac
	sed -i.bak 's/"polout Version [^ ]* /"polout Version $(NEW) /' src/LoutCommand.Mod
	sed -i.bak 's/"poprg2lout Version [^ ]* /"poprg2lout Version $(NEW) /' src/poprg2lout.Mod
	for f in $$(grep -l '^00 polout Version ' test/cases/*/*.li); do \
	  sed -i.bak '1s/^00 polout Version [^ ]* /00 polout Version $(NEW) /' $$f && rm -f $$f.bak || exit 1; \
	done
	sed -i.bak 's/^## Unreleased$$/## $(NEW) ($(DATE))/' NEWS.md
	rm -f src/LoutCommand.Mod.bak src/poprg2lout.Mod.bak NEWS.md.bak
	@grep -n 'Version $(NEW) ' src/LoutCommand.Mod src/poprg2lout.Mod test/cases/*/*.li

dist:
	@git diff --quiet HEAD -- || { echo "dist: the tracked files differ from HEAD; commit first"; exit 1; }
	@[ -n '$(VERSION)' ] && [ '$(VERSION)' = '$(PRG_VERSION)' ] || \
	  { echo "dist: polout's version ($(VERSION)) and poprg2lout's ($(PRG_VERSION)) differ"; exit 1; }
	@git show HEAD:NEWS.md 2>/dev/null | grep -Eq '^## $(subst .,\.,$(VERSION)) \([0-9]{4}-[0-9]{2}-[0-9]{2}\)' || \
	  { echo "dist: HEAD's NEWS.md has no section \"## $(VERSION) (yyyy-mm-dd)\""; exit 1; }
	@if t=$$(git rev-parse -q --verify 'refs/tags/v$(VERSION)^{commit}'); then \
	  [ "$$t" = "$$(git rev-parse HEAD)" ] || { echo "dist: v$(VERSION) is tagged on another commit"; exit 1; }; \
	fi
	rm -rf $(DIST_DIR)
	mkdir -p $(DIST_DIR)
	@# straight from git, with git's modes and the commit's time, so that
	@# the same commit gives the same tarball (git 2.40's virtual files)
	git -c tar.umask=022 archive --prefix=$(DIST_NAME)/ \
	  --add-virtual-file=$(DIST_NAME)/COMMIT:"$$(git rev-parse HEAD)" HEAD \
	  | gzip -9n > $(DIST_TARBALL)
	$(MAKE) --no-print-directory manuals
	cp $(MANUAL_PDFS) $(DIST_DIR)
	cd $(DIST_DIR) && $(SHA256) $(DIST_NAME).tar.gz $(MANUALS:%=lout-%.pdf) > SHA256SUMS
	@cat $(DIST_DIR)/SHA256SUMS

# Unpacked in $(DISTCHECK_DIR), the tarball must build and pass make
# test, install, with its manuals, into a staging directory where polout
# -V says the version, and uninstall from it leaving nothing.
distcheck: dist
	rm -rf $(DISTCHECK_DIR)
	mkdir -p $(DISTCHECK_DIR)/stage
	gzip -dc $(DIST_TARBALL) | tar -xf - -C $(DISTCHECK_DIR)
	cd $(DISTCHECK_DIR)/$(DIST_NAME) && $(MAKE) --no-print-directory test
	cd $(DISTCHECK_DIR)/$(DIST_NAME) && $(MAKE) --no-print-directory install install-manuals \
	  PREFIX=/usr/local DESTDIR=$(CURDIR)/$(DISTCHECK_DIR)/stage >/dev/null
	for m in $(MANUALS); do \
	  qpdf --check $(DISTCHECK_DIR)/stage/usr/local/share/doc/polout/lout-$$m.pdf >/dev/null || exit 1; \
	done
	$(DISTCHECK_DIR)/stage/usr/local/bin/polout -V 2>&1 | grep 'polout Version $(VERSION) '
	cd $(DISTCHECK_DIR)/$(DIST_NAME) && $(MAKE) --no-print-directory uninstall \
	  PREFIX=/usr/local DESTDIR=$(CURDIR)/$(DISTCHECK_DIR)/stage >/dev/null
	@# uninstall removes what it made up to $(PREFIX), not the directories above it
	@[ ! -e $(DISTCHECK_DIR)/stage/usr/local ] || \
	  { echo "distcheck: uninstall left:"; find $(DISTCHECK_DIR)/stage/usr/local; exit 1; }
	rm -rf $(DISTCHECK_DIR)
	@echo "distcheck: $(DIST_NAME).tar.gz builds, passes its tests, sets its manuals, installs and uninstalls"

dist-sign:
	@[ -f $(DIST_DIR)/SHA256SUMS ] || { echo "dist-sign: no $(DIST_DIR)/SHA256SUMS; make dist first"; exit 1; }
	cd $(DIST_DIR) && $(SHA256) -c SHA256SUMS
	rm -f $(DIST_DIR)/SHA256SUMS.asc
	gpg --armor --detach-sign $(if $(GPG_KEY),--local-user $(GPG_KEY)) \
	  --output $(DIST_DIR)/SHA256SUMS.asc $(DIST_DIR)/SHA256SUMS
	gpg --verify $(DIST_DIR)/SHA256SUMS.asc $(DIST_DIR)/SHA256SUMS
