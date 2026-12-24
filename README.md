# Retina

A fast, minimal desktop app for composing images: photos, type and shapes on an artboard. It works fully offline, and it keeps every version of everything you make.

![Retina, with a design, its layers and its history](docs/screenshot.png)

Built in [Blood](https://github.com/anomalyco/blood) for Apple Silicon Macs on macOS 15 or later.

## Install it

On your Mac, in a clone of this repository:

```sh
./scripts/install-mac.sh
```

That downloads the latest build and puts Retina in your Applications folder. You only do it once: **Retina updates itself after that**. When you open it, it checks for a newer build and restarts into it. If you're already working on a design, it offers a Restart button instead, and otherwise updates when you quit. **Settings** (Cmd-,) shows the version you have and has a button to check for a newer one. Updates use the git access your Mac already has to this repository, so it can stay private.

## Release it

Push to `main`. The [Release workflow](.github/workflows/release.yml) tests the code, builds the app on a Mac, checks that the app opens and can update itself, and publishes it. If any step fails, nothing is published. Changes to only documentation are skipped.

### Signing

Releases that anyone can download need an Apple Developer account. Set it up once, on your Mac:

```sh
./scripts/setup-signing.sh
```

It walks you through Apple's two pages, checks the results and saves them as this repository's GitHub secrets. From then on, each release is signed, notarized by Apple and published as `Retina.dmg` on the [Releases page](https://github.com/ngineer101/retina/releases/latest). Copies downloaded from there update themselves from the same page, which needs this repository to be public, and accept only updates signed by the same developer.

Without signing, releases still reach copies installed with the script, but there's no download.

## Build it yourself

You need Blood 0.0.19 and the Xcode command line tools. A build you make yourself doesn't update itself.

```sh
blood pkg fetch   # once, in a new clone
./scripts/build-mac.sh
open dist/Retina.app
```

To open images from the terminal, pass their paths: `dist/Retina.app/Contents/MacOS/Retina photo.jpg`.

## Use it

Add PNG, JPEG, HEIC, WebP, GIF and BMP images. HEIC photos, as iPhones take them, are converted to high-quality JPEGs as they come in. Photos with a wider range of colors, such as Display P3 and Adobe RGB, are shown and exported in their true colors as sRGB; the original file is kept as it was.

| Do this | Like this |
| --- | --- |
| Add an image, text, rectangle, ellipse | `I`, `T`, `R`, `O` |
| Add a 3D object | `D` |
| Rotate a 3D object | Double-click it, then drag |
| Edit text | Double-click it, or press Return |
| Crop or straighten a photo | Select it, then `C` |
| Remove something from a photo | Select it, then `E` |
| Hide part of a layer, or fade it out | Select it, then `M` |
| Move a photo inside its frame | Double-click the photo, then drag |
| Keep proportions, or free them | Hold Shift while resizing |
| Turn in 15° steps | Hold Shift while turning |
| Nudge by 1 or 10 | Arrow keys, with Shift for 10 |
| Zoom, fit | Cmd-scroll, Cmd-0 |
| Pan | Scroll, or hold Space and drag |
| Select several layers | Shift-click them, hold Shift and drag a box around them, or Cmd-A |
| Group, ungroup | Cmd-G, Shift-Cmd-G |
| Edit a layer inside a group | Double-click it; Escape steps back out |
| Raise, lower | Cmd-], Cmd-[ |
| Duplicate, paste, export | Cmd-D, Cmd-V, Cmd-E |
| Undo, redo | Cmd-Z, Shift-Cmd-Z |
| History, layers | `H`, `L` |
| Settings | Cmd-, |

## Crop

Select a photo and press `C`, or click the crop button beside its name. Drag the box or its handles, or choose a shape such as 4:5 or 9:16. Hold Shift to keep the box's proportions. Return finishes; Escape leaves everything as it was.

**Photo and page** makes the page match the crop, which is what you want when the photo is the whole picture. **Photo** keeps the page the size it is.

To level a horizon, drag **Straighten**, or drag anywhere outside the box to turn the photo. The box shrinks just enough that no empty corners show.

Nothing is cut away. Crop again to bring back what was outside.

## Clean up

Select a photo and press `E`, or click the eraser beside its name. Brush over what you want to remove, or draw a line around it. Let go, and Retina fills the place with what surrounds it. This happens on your computer; nothing is sent anywhere.

It works best on things that stand apart from their background: people in the distance, litter, wires, signs, spots. Take in the shadow too. Where a lot of detail is hidden behind the object, the filling is a guess; going over what looks wrong a second time often helps.

The original is kept. Undo takes back one removal at a time, and **Restore original** takes back all of them, even after you close the design. Escape stops a removal that is still being worked out. `[` and `]` change the brush size.

## Masks

Select a photo, text, a shape or a 3D object and press `M`, or click the mask button beside its name. Nothing is erased: whatever you hide can be brought back later, and each stroke can be undone.

- **Hide** paints parts away. **Bring back** paints them in again, and shows what is hidden faintly so you can see where. Hold Shift to do the opposite for one stroke, or press `X` to switch.
- **Fade** blends the layer into what is behind it. Pick a side, or drag on the page to draw the fade yourself: it shows in full where you start and is gone where you stop. Hold Shift to keep it straight.

`[` and `]` change the brush size. The brush stays the same size on your screen, so zoom in to paint fine details. On a photo the mask stays with what is pictured, so you can crop or straighten afterwards. Clicking a part that is hidden selects what is behind it.

## Groups

Select two or more layers and press `Cmd-G`. A group moves, resizes, turns, fades, hides, duplicates and deletes as one. Double-click a layer to work on it alone; from there, one click reaches the others in the group.

In the layer list (`L`), drag layers to reorder them, or in and out of a group. Shift-click selects a range and Cmd-click adds one.

## Blend modes

**Blend**, above Opacity, sets how a layer or a group mixes with what is under it: Multiply for shadows and textures, Screen for light, Overlay for contrast, and so on. Move over the list, or press Up and Down, to see each one on the page; click or press Return to keep it, or Escape to leave things as they were.

A group set to Normal lets its layers blend with the page. Any other mode blends the group as one picture.

## Curves

Select a photo and open **Curves**, under Light. Drag the line to brighten or darken that part of the light, for all colors or for red, green or blue alone. The photo's histogram is drawn behind it. To remove a point, double-click it or drag it out of the graph.

## 3D

Click the cube (or press `D`) to add 3D text, a sphere or a box. Choose a material (gloss, metal, glass or matte), a color, the depth and roundness, and where the light comes from. The page shows around the object, so it can sit behind or in front of anything else.

Retina follows rays of light as they bounce, on your Mac and offline. You see a rough picture straight away and it sharpens while you carry on; export once it's done. A 3D object stays editable, including in old versions.

## Versions

Every finished edit is saved as a version. There is no Save button to forget.

- **History** shows each version as a picture. Click one to go back to it, and name the ones that matter.
- **Editing an old version starts a fork.** The original line stays exactly as it was, and you can switch between them.
- **Undoing and then editing loses nothing.** The undone edits stay available under "Show undone edits".

Designs live in `~/Library/Application Support/Retina`, one folder each. Images and versions are stored once under the BLAKE3 hash of their contents, so a hundred versions of a design hold one copy of its photo. Finished 3D pictures are kept in `renders`, and are made again if you delete them. Set `RETINA_HOME` to keep them elsewhere.

## AI (optional)

Apart from checking for updates, Retina makes no network requests unless you add your own API key and send a request. The key is kept in the macOS Keychain. It takes a [Gemini key](https://aistudio.google.com/apikey) or an OpenAI key and tells them apart by how they start. Image models are paid, and each picture made is billed by the provider.

Click the sparkle button (or press `A`) to open the AI panel. It helps you get a key the first time, then says which image it will change. You can:

- **Create an image** with nothing selected.
- **Change a photo or a cut-out** by selecting it and saying what should change. Cut-outs stay transparent and in place.
- **Remove the background** with real transparency (Gemini).
- **Split a photo into layers** (Gemini). You get a filled-in background and each subject as its own layer, exactly where it was. To choose the parts, name them: `Split into layers: cup, spoon`.

The selected image and your words go to the provider. While it works, the panel shows each step and the time taken, and the part of the page being changed is lit up. You can keep editing, close the panel, or cancel. The result arrives as a new version, with **Before** and **After** to compare. If something goes wrong, the panel says why and keeps your words so you can try again.

| Variable | Gemini key | OpenAI key |
| --- | --- | --- |
| `RETINA_AI_MODEL` | `gemini-nano-banana-3` | `gpt-image-1` |
| `RETINA_AI_URL` | `https://generativelanguage.googleapis.com/v1beta` | `https://api.openai.com/v1` |
| `RETINA_AI_KEY` | the key in the Keychain | the key in the Keychain |

Any server that speaks the OpenAI Images API works too: set `RETINA_AI_URL` to it.

## Develop

```sh
blood check          # types, ownership and failures
blood test core      # documents, text, rendering, history
```

- `core/` is the engine: the document, type layout, the renderer, 3D (`solid.blood` and `trace.blood`) and version history. It has no UI.
- `app/` is the window: `state.blood` holds every action, `view.blood` draws, `main.blood` runs the loop.

## License

Retina is under the [MIT License](LICENSE). The bundled fonts are under the SIL Open Font License; the licences are beside them in `assets/fonts`.
