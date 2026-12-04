# Talon logo

`talon-logo.svg` is the final logo (exported from `editor.html`). Do not edit it by hand.

## Files

| File | Use |
|---|---|
| `talon-logo.svg` | The logo. Wide viewBox, transparent. |
| `editor.html` | Editor for the logo shape. Open it in a browser. Add `?test` to run the self-test. |
| `icons/favicon.svg` | Browser tab icon (modern browsers). Square, transparent. The logo touches the left and right edges. |
| `icons/favicon.ico` | Browser tab icon (old browsers). 16, 32 and 48 px. |
| `icons/favicon-16x16.png`, `favicon-32x32.png`, `favicon-48x48.png` | PNG favicons, transparent. |
| `icons/apple-touch-icon.png` | iOS home screen icon. 180x180, pale background (iOS fills transparency with black). |
| `icons/icon-192.png`, `icons/icon-512.png` | Web app icons. Transparent. |
| `icons/icon-maskable-512.png` | Android maskable icon. Opaque background. The logo is inside the central 80%. |
| `icons/site.webmanifest` | Web app manifest. Lists the 3 icons above. `theme_color` is `#7c38f5`. |
| `icons/logo-square.svg` | Square logo on a pale background, for social avatars. |
| `icons/logo-square-512.png`, `icons/logo-square-1024.png` | PNG of the same, for example for the GitHub org avatar. |
| `icons/social-preview.png` | GitHub repository social preview. 1280x640, pale background, logo, name and tagline inside the central 1200x600. |
| `logo-concept.png` | The concept picture that the editor traces (underlay). |
| `src/` | Tools: `make-icons.py` and `make-icons.sh` make the icons. The `concept_*` files and `test-editor.sh` belong to the editor. |

## Margins

| Icons | Margin |
|---|---|
| `favicon.*`, `icon-192.png`, `icon-512.png` | None at the sides. The logo touches the left and right edges and is centred vertically. |
| `apple-touch-icon.png` | 12% padding (iOS rounds the corners). |
| `icon-maskable-512.png` | Logo width 64%, inside the 80% safe zone (Android masks it). |
| `logo-square.*` | 10% padding (avatars are often cropped to a circle). |

## HTML tags

```html
<link rel="icon" href="/favicon.ico" sizes="48x48">
<link rel="icon" href="/favicon.svg" type="image/svg+xml">
<link rel="apple-touch-icon" href="/apple-touch-icon.png">
<link rel="manifest" href="/site.webmanifest">
<meta name="theme-color" content="#7c38f5">
```

Put the files from `icons/` at the paths you use in the tags. Keep `site.webmanifest` in the same folder as the icons it names.

## Make the icons again

```
logo/src/make-icons.sh
```

The script reads `talon-logo.svg`, renders it with headless Chrome (capped scope, temp files in `.tmp/`) and writes `logo/icons/`. It needs `python3` with PIL, `google-chrome` and `systemd-run`.

## Test the editor

```
logo/src/test-editor.sh
```

The last line must be `TEST PASS`.
