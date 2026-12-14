# Third-party notices

titan-cui is MIT licensed (`LICENSE`). Every `cui` provider it builds
(`cui.so`, `cui.a`, `cui.dll`) statically embeds CUI, which is vendored in
`vendor/cui/` from our `mascarenhas/CUI` fork (see `vendor/cui/VENDOR.md`), and
CUI's own bundled third-party works listed below. Their licenses apply to those
parts; distribute these notices with binaries that contain the `cui` provider.

## CUI

- Upstream: https://github.com/mascarenhas/CUI (commit `c9d0e81e`, fork of https://github.com/yappologistic/CUI `084e6f3`)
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

## Wayland protocol code (Linux and BSD providers)

Providers built with the Wayland backend (`CUI_PLATFORM=linux`, the default
on Linux and the BSDs, or `CUI_PLATFORM=wayland`) embed interface tables that
`wayland-scanner` generates at build time from the system's protocol
descriptions: `wayland.xml` (Wayland core: © 2008-2011 Kristian Høgsberg,
© 2010-2011 Intel Corporation, © 2012-2013 Collabora, Ltd.) and, from
wayland-protocols, `xdg-shell` (© 2008-2013 Kristian Høgsberg, © 2013 Rafael
Antognolli, © 2013 Jasper St. Pierre, © 2010-2013 Intel Corporation,
© 2015-2017 Samsung Electronics Co., Ltd, © 2015-2017 Red Hat Inc.),
`viewporter` (© 2013-2016 Collabora, Ltd.), `xdg-decoration-unstable-v1`
(© 2018 Simon Ser) and `fractional-scale-v1` (© 2022 Kenny Levinsen). They
are licensed under the following terms:

```text
Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice (including the next
paragraph) shall be included in all copies or substantial portions of the
Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

The system libraries (libwayland, libxkbcommon, libX11, libEGL, libGL) are
loaded at run time and are not part of the provider.

## Tools

- `scripts/` and the Titan modules in `src/` are part of titan-cui (MIT).
- The binding generator reads `gen/cui-api.json`, produced by CUI's MIT-licensed
  `vendor/cui/tools/export_api.py`.
