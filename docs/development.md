# Development Guide

## Prerequisites

- Ruby 3.x or later (tested with 4.0)
- Node.js (only needed for `rake wasm:fetch_runtime` — uses `npm pack`)
- Python 3 (for `rake wasm:serve`)
- `rbwasm` CLI (bundled with the `ruby_wasm` gem; comes in via Gemfile)

```bash
bundle install
```

## Cycle 1: Library code changes

Edit Ruby code under `lib/`, then run the spec suite.

```bash
bundle exec rake spec
```

To also run RuboCop:

```bash
bundle exec rake          # default: rubocop + spec
```

## Cycle 2: Dictionary rebuild

Run this when you change the on-disk dictionary format (the `Hash` written into `dict/sysdic.gz`) or want to incorporate updates from mecab-ipadic.

### One-time setup: download mecab-ipadic source

```bash
mkdir -p dict
wget -O dict/mecab-ipadic.tgz \
  "https://drive.google.com/uc?export=download&id=0B4y35FiV1wh7MWVlSDBCSXZMTXM"
tar xzf dict/mecab-ipadic.tgz -C dict
```

You should now have `dict/mecab-ipadic-2.7.0-20070801/` with `*.csv`, `unk.def`, `matrix.def`.

### Rebuild

```bash
bundle exec rake dictionary
```

This regenerates `dict/sysdic.gz`. The task prints the new SHA1 at the end — copy it into `lib/suika/tagger.rb` (the `DICTIONARY_KEY` constant) so the integrity check passes.

```ruby
DICTIONARY_KEY = '<paste new SHA1 here>'
```

Re-run the specs to confirm:

```bash
bundle exec rake spec
```

## Cycle 3: Browser WASM build

After validating changes locally, rebuild the WASM artifacts.

```bash
bundle exec rake wasm:build
```

This runs two sub-tasks:

1. `wasm:fetch_runtime` — downloads `@ruby/4.0-wasm-wasi` via `npm pack` and extracts `dist/ruby+stdlib.wasm` (idempotent: skipped if already present).
2. `wasm:pack` — runs `rbwasm pack` to mount `lib/` at `/lib` and `dict/` at `/dict` inside a new `dist/suika.wasm`, then copies it to `examples/browser/suika.wasm`.

To force a fresh runtime download, run `rake wasm:clean` first.

## Cycle 4: Browser smoke test

```bash
bundle exec rake wasm:serve
```

Open http://localhost:8765 in a browser. The page fetches `suika.wasm`, boots the Ruby VM, and exposes a textarea + Parse button. Edit the input, click Parse, and you should see token output.

Stop with Ctrl-C.

## Putting it all together

A typical end-to-end iteration looks like:

```bash
# 1. edit lib/suika/*.rb
bundle exec rake spec

# 2. (only if dict format changed)
bundle exec rake dictionary
# update DICTIONARY_KEY in lib/suika/tagger.rb
bundle exec rake spec

# 3. rebuild wasm
bundle exec rake wasm:build

# 4. browser check
bundle exec rake wasm:serve
```

## File map

| Path | Purpose | Tracked in git? |
|---|---|---|
| `lib/suika/*.rb` | Ruby source | yes |
| `dict/sysdic.gz` | Compiled dictionary | yes |
| `dict/mecab-ipadic-2.7.0-20070801/` | Source dictionary (download) | no |
| `dist/ruby+stdlib.wasm` | Prebuilt Ruby runtime | no (gitignored) |
| `dist/suika.wasm` | Packed WASM artifact | no (gitignored) |
| `examples/browser/index.html` | Browser demo | yes |
| `examples/browser/suika.wasm` | WASM copy for the demo | no (gitignored) |
