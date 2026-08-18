# Convert ABBYY Lingvo .lsd dictionaries into dictd databases.
#
# LSD_DIR must point at the directory holding your .lsd files. It is specific
# to your machine, so there is no default. Override any of the rest on the
# command line, e.g.
#     make LSD_DIR=/path/to/lsd PORT=2828 serve

LSD_DIR   ?=
DICTD_DIR ?= /usr/share/dictd
DICTD_CONF?= /etc/dictd/dictd.conf
PORT      ?= 12628
MANIFEST  ?= dictionaries.txt

export LSD_DIR

DBS   := $(shell awk 'NF {print $$2}' $(MANIFEST))
DICTS := $(addprefix build/,$(addsuffix .dict.dz,$(DBS)))

.PHONY: all serve stop conf install clean distclean check
all: $(DICTS)

# The decompiler is a submodule pinned to a reviewed commit, rather than
# whatever its default branch holds when someone happens to build.
LSDREADER := lsdreader/lingvoreader/lsdreader.py

$(LSDREADER):
	git submodule update --init

build/%.dict.dz: $(MANIFEST) bin/dsl2text.py bin/build.sh | $(LSDREADER)
	@[ -n "$(LSD_DIR)" ] || { echo "make: set LSD_DIR to the directory holding your .lsd files" >&2; exit 1; }
	@bin/build.sh $$(awk -v d=$* 'NF && $$2==d {print $$1}' $(MANIFEST)) $*

# A dictd serving straight out of build/, no root and no system files touched.
serve: $(DICTS)
	@bin/make-conf.sh $(CURDIR)/build > build/dictd-local.conf
	dictd -c $(CURDIR)/build/dictd-local.conf --port $(PORT) \
	      --pid-file $(CURDIR)/build/dictd.pid -L $(CURDIR)/build/dictd.log
	@echo "serving $(words $(DBS)) dictionaries on port $(PORT)"

stop:
	@kill $$(cat build/dictd.pid 2>/dev/null) 2>/dev/null && echo stopped || echo "not running"

conf: $(DICTS)
	@bin/make-conf.sh $(DICTD_DIR)

# Needs root: copies the databases system-wide and registers them with dictd.
install: $(DICTS)
	install -m 644 build/*.dict.dz build/*.index $(DICTD_DIR)/
	bin/make-conf.sh $(DICTD_DIR) >> $(DICTD_CONF)
	systemctl restart dictd

# Headwords must carry no markup, and no definition line may start in column 0,
# which a client would read as the next headword.
check: $(DICTS)
	@grep -l '\[/' build/*.index || echo "indexes clean of markup"
	@python3 -c "import gzip,glob;\
	bad=sum(1 for f in glob.glob('build/*.dict.dz')\
	for a,b in zip(gzip.open(f,'rt',errors='replace').read().split(chr(10))[:-1],\
	gzip.open(f,'rt',errors='replace').read().split(chr(10))[1:])\
	if a.startswith(' ') and a.strip() and b.strip() and not b.startswith(' '));\
	print('column-0 continuations:', bad, '(one per database is dictfmt metadata)')"

clean:
	rm -rf build
distclean: clean
	rm -rf dsl
