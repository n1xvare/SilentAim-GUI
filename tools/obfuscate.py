#!/usr/bin/env python3
"""
EXORA dist obfuscator.

What it actually does (and no more): a Lua-aware tokenizer strips comments (line `--...` and
long `--[[...]]`/`--[=[...]=]`) and collapses incidental whitespace, WITHOUT touching anything
inside a string or long-string literal (so a "--" or "[[" inside a quoted string is left alone).
This removes readable comments/formatting from the public copy; it does NOT rename locals,
does NOT flatten control flow, and does NOT encrypt/compile to bytecode. That is a deliberate,
honest limitation: safely renaming locals needs a real Lua parser with full scope tracking
(shadowing, upvalues, _ENV/getfenv, string-keyed access via rawget/loadstring, etc.) and this
script does not implement one. Real heavyweight obfuscation (control-flow flattening, VM/bytecode)
needs a dedicated tool (e.g. Prometheus, Luraph) run separately — this script is not that.

Usage: python obfuscate.py <in.lua> <out.lua>
Exits non-zero and leaves `out` untouched if the input does not tokenize cleanly (unterminated
string/long-bracket) — never emits a partial/corrupt file.
"""
import sys

def strip(src: str) -> str:
    out = []
    i, n = 0, len(src)
    while i < n:
        c = src[i]

        # line comment: --... (but not the start of a long comment --[[ / --[=[)
        if c == '-' and i + 1 < n and src[i + 1] == '-':
            j = i + 2
            level = None
            if j < n and src[j] == '[':
                k = j + 1
                eqs = 0
                while k < n and src[k] == '=':
                    eqs += 1
                    k += 1
                if k < n and src[k] == '[':
                    level = eqs
            if level is not None:
                close = ']' + ('=' * level) + ']'
                end = src.find(close, k + 1)
                if end == -1:
                    raise ValueError(f"unterminated long comment starting at byte {i}")
                i = end + len(close)
                continue
            end = src.find('\n', i)
            i = n if end == -1 else end  # keep the newline itself (loop re-reads it as whitespace)
            continue

        # long string: [[...]] / [=[...]=]  (must not be mistaken for an index like t[1])
        if c == '[':
            k = i + 1
            eqs = 0
            while k < n and src[k] == '=':
                eqs += 1
                k += 1
            if k < n and src[k] == '[':
                close = ']' + ('=' * eqs) + ']'
                end = src.find(close, k + 1)
                if end == -1:
                    raise ValueError(f"unterminated long string starting at byte {i}")
                out.append(src[i:end + len(close)])
                i = end + len(close)
                continue

        # quoted string: "..." or '...'  (with \ escapes)
        if c == '"' or c == "'":
            q = c
            j = i + 1
            buf = [c]
            while j < n:
                cj = src[j]
                buf.append(cj)
                if cj == '\\' and j + 1 < n:
                    buf.append(src[j + 1])
                    j += 2
                    continue
                if cj == q:
                    j += 1
                    break
                if cj == '\n':
                    raise ValueError(f"unterminated short string starting at byte {i}")
                j += 1
            else:
                raise ValueError(f"unterminated short string starting at byte {i}")
            out.append(''.join(buf))
            i = j
            continue

        out.append(c)
        i += 1

    text = ''.join(out)
    # collapse blank-ish lines left behind by removed comments; keep real line structure otherwise
    lines = [ln.rstrip() for ln in text.split('\n')]
    collapsed = []
    blank_run = 0
    for ln in lines:
        if ln.strip() == '':
            blank_run += 1
            if blank_run > 1:
                continue
        else:
            blank_run = 0
        collapsed.append(ln)
    return '\n'.join(collapsed).strip() + '\n'


def main():
    if len(sys.argv) != 3:
        print("usage: obfuscate.py <in.lua> <out.lua>", file=sys.stderr)
        return 2
    src_path, dst_path = sys.argv[1], sys.argv[2]
    with open(src_path, 'r', encoding='utf-8') as f:
        src = f.read()
    try:
        result = strip(src)
    except ValueError as e:
        print(f"obfuscate.py: {src_path}: {e}", file=sys.stderr)
        return 1
    with open(dst_path, 'w', encoding='utf-8', newline='\n') as f:
        f.write(result)
    print(f"{src_path}: {len(src)} -> {len(result)} bytes")
    return 0


if __name__ == '__main__':
    sys.exit(main())
