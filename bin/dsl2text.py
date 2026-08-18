#!/usr/bin/env python3
"""Render an ABBYY Lingvo DSL dictionary as plain text for dictfmt.

Lingvo's markup is tolerated rather than parsed: tags are paired but freely
interleaved ([p][i]x[/i][/p] and [p][i]x[/p][/i] both occur), so a strict
nesting parser would reject real dictionaries. Everything here is a
token-level substitution, which cannot fail on overlap.

Output follows the DICT convention that dictionary.el implements: structure
carried by leading spaces, and cross-references wrapped in braces, which the
client turns into buttons that search for the referenced word.
"""
import argparse
import re
import sys

# Placeholders for backslash-escaped literals, so unescaping cannot resurrect
# a bracket into something the tag patterns would then eat.
ESC = {r'\[': '\x00', r'\]': '\x01', '\\\\': '\x02'}
UNESC = {'\x00': '[', '\x01': ']', '\x02': '\\'}

# Dropped with their content: audio filenames with no sound archive to play,
# and Lingvo's non-translatable service spans.
DROP_SPANS = re.compile(r'\[s\].*?\[/s\]|\[!trs\].*?\[/!trs\]', re.S)

INDENT = re.compile(r'\[m(\d)\]')
REF = re.compile(r'\[ref[^\]]*\](.*?)\[/ref\]', re.S)
TRANSCRIPTION = re.compile(r'\[t\](.*?)\[/t\]', re.S)
# Any remaining tag: decorative or zone markers whose text we keep.
# Stress tags ([']) mark the accented vowel of a Russian headword. They are
# dropped rather than rendered: dictd uses one string as both the index key
# and the displayed text, so a headword carrying an accent is a headword
# nobody can type.
ANY_TAG = re.compile(r"\[/?[a-z!*'][a-z0-9]*(?:\s+[^\]]*)?\]", re.I)


# dictfmt -f wants one line of headwords and definitions indented; it spends
# the first space marking the line as a definition rather than a new headword,
# so bodies are written one column deeper than they should arrive.
# The separator lets several headwords share a single article.
HEADWORD_SEP = '%%%'


def render(body, keep_ipa=True, link_refs=True):
    for lit, ph in ESC.items():
        body = body.replace(lit, ph)
    body = DROP_SPANS.sub('', body)
    # DSL spends braces on non-indexed headword parts ("{(}'{)}cuz of"), which
    # would otherwise reach the client as spurious cross-reference buttons.
    body = body.replace('{', '').replace('}', '')
    body = REF.sub(r'{\1}' if link_refs else r'\1', body)
    # Lingvo already wraps transcriptions in escaped brackets, so adding our
    # own delimiters here would double them.
    body = TRANSCRIPTION.sub(r'\1' if keep_ipa else '', body)
    depth = INDENT.search(body)
    body = INDENT.sub('', body).replace('[/m]', '')
    body = ANY_TAG.sub('', body)
    for ph, lit in UNESC.items():
        body = body.replace(ph, lit)
    body = re.sub(r'[ \t]+', ' ', body).strip()
    if depth:
        body = '  ' * int(depth.group(1)) + body
    return body


def entries(path, **kw):
    with open(path, encoding='utf-16') as fp:
        headwords, body = [], []
        for line in fp:
            line = line.rstrip('\n').replace('﻿', '')
            if line.startswith('#') or (not line.strip() and not body):
                continue
            if line.startswith((' ', '\t')):
                body.append(render(line, **kw))
            else:
                if headwords and body:
                    yield headwords, body
                    headwords, body = [], []
                elif body:
                    headwords, body = [], []
                # A headword is an index key, not prose: no links inside it.
                headwords.append(render(line, keep_ipa=kw.get('keep_ipa', True),
                                        link_refs=False))
        if headwords and body:
            yield headwords, body


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('dsl')
    p.add_argument('-o', '--output', default='-')
    p.add_argument('--no-ipa', action='store_true',
                   help='drop phonetic transcriptions')
    p.add_argument('--no-links', action='store_true',
                   help='leave cross-references as plain text')
    args = p.parse_args()
    out = sys.stdout if args.output == '-' else open(args.output, 'w', encoding='utf-8')
    n = 0
    for headwords, body in entries(args.dsl, keep_ipa=not args.no_ipa,
                                   link_refs=not args.no_links):
        out.write(HEADWORD_SEP.join(headwords) + '\n')
        for b in body:
            out.write(' ' * 9 + b + '\n' if b else '\n')
        out.write('\n')
        n += 1
    if out is not sys.stdout:
        out.close()
    print('%d entries' % n, file=sys.stderr)


if __name__ == '__main__':
    main()
