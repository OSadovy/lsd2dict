# Lingvo dictionaries as a local DICT server

ABBYY Lingvo ships its dictionaries as `.lsd`, a proprietary compiled format
that only Lingvo reads. This converts dictionaries you already own into
[dictd](https://dict.org) databases, so any RFC 2229 client can query them
offline — the `dict` command line tool, Emacs (`M-x dictionary-search`),
GNOME Dictionary, or a phone app pointed at your machine. Conversion runs in
two stages: [lsdreader](https://github.com/sv99/lsdreader) decompiles `.lsd`
into DSL, Lingvo's own markup format, and `bin/dsl2text.py` renders that DSL
into the plain text dictd expects, which `dictfmt` and `dictzip` turn into a
database.

The rendering is where the judgement lives. DICT is a 1997 protocol with no
markup: structure is carried by leading whitespace and cross-references are
wrapped in braces, which clients turn into followable links. So Lingvo's
sense nesting (`[m1]`, `[m2]`) becomes indentation, `[ref]` becomes `{...}`,
transcriptions and usage labels are kept as text, and audio references are
dropped. Two details are
easy to get wrong and silently break lookups rather than erroring: Russian and
Ukrainian headwords carry stress tags (`кн[']и[/']га`) which must be stripped,
because dictd uses one string as both the index key and the displayed text and
nobody can type an accent; and `dictfmt` rewraps long definitions by default,
continuing them in column 0 where they are indistinguishable from the next
headword. `make check` tests for both.

## Install

The decompiler is a submodule, pinned to a reviewed commit rather than to
whatever its default branch holds at build time, so clone recursively:

```sh
git clone --recursive <this repo>
# or, in an existing clone
git submodule update --init
```

You need `python3`, `git`, and dictd's build tools — on Debian or Ubuntu,
`sudo apt install dictd dictfmt` (which brings `dictzip`). Then point
`LSD_DIR` at your Lingvo `.lsd` files; nothing else needs configuring.

## Use

```sh
make LSD_DIR=/path/to/lsd        # build every dictionary in dictionaries.txt
make check                       # verify markup and layout
make serve PORT=12628            # run dictd out of build/, no root needed
make stop
sudo make install                # copy to /usr/share/dictd and register
```

`dictionaries.txt` maps source file to database name and is the serving order:
dictd answers a `*` search in config order, so put general dictionaries before
specialised ones. Only the built databases are tracked as build products —
`dsl/` and `build/` are generated and ignored, so a fresh clone rebuilds them
from the `.lsd` sources.

MIT licensed, as is the bundled decompiler.
