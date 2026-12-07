# Third-party notices

titan-cui is MIT licensed (`LICENSE`). Every `cui` provider it builds
(`cui.so`, `cui.a`, `cui.dll`) statically embeds CUI, which is vendored in
`vendor/cui/` with the patches listed in `vendor/cui/VENDOR.md`, and CUI's own
bundled third-party works listed below. Their licenses apply to those parts;
distribute these notices with binaries that contain the `cui` provider.

## CUI

- Upstream: https://github.com/yappologistic/CUI (version 1.5.0, commit `094e16c2`)
- Location: `vendor/cui/`
- License: MIT, reproduced below and in `vendor/cui/LICENSE`

```text
MIT License

Copyright (c) 2026 The CUI authors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Works bundled by CUI

From `vendor/cui/THIRD_PARTY.md` (paths are relative to `vendor/cui/`):

| Component | Where | License |
|---|---|---|
| Inter (Rasmus Andersson) | `assets/fonts/Inter-*.ttf`, embedded in `src/cui_font_data.c` | SIL Open Font License 1.1, see `assets/fonts/LICENSE-Inter.txt` |
| Geist and Geist Mono (Vercel) | `assets/fonts/Geist*.ttf`, embedded | SIL Open Font License 1.1, see `assets/fonts/LICENSE-Geist.txt` |
| Lucide icons | `assets/fonts/Lucide-CUI.ttf`, embedded; `include/cui/cui_icons.h` | ISC, see `assets/fonts/LICENSE-Lucide.txt` |
| Unicode 17.0.0 data (Unicode, Inc.) | Generated `src/cui_bidi_data.h`, `src/cui_joining.h` and `src/cui_emoji_data.h` (emoji names and order from emoji-test.txt); generators in `tools/` | Unicode License V3, see `third_party/LICENSE-Unicode.txt` |
| stb_truetype, stb_image, stb_image_write, stb_rect_pack (Sean Barrett) | `third_party/` | Public domain (or MIT) |

The fonts are subsets of the originals (Latin, Latin-1, Latin Extended-A and common symbols). Under the OFL the subsets keep their original names only as embedded data; they are not distributed as separate font products.

The license texts are in `vendor/cui/assets/fonts/LICENSE-Inter.txt`,
`vendor/cui/assets/fonts/LICENSE-Geist.txt`,
`vendor/cui/assets/fonts/LICENSE-Lucide.txt` and
`vendor/cui/third_party/LICENSE-Unicode.txt`; the stb libraries carry their
license at the end of each header in `vendor/cui/third_party/`.

## Tools

- `scripts/` and the Titan modules in `src/` are part of titan-cui (MIT).
- The binding generator reads `gen/cui-api.json`, produced by CUI's MIT-licensed
  `vendor/cui/tools/export_api.py`.
