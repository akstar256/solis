<div align="center">

<img src="App/Assets.xcassets/AppIcon.appiconset/Icon.png" alt="Solis App Icon (Light)" width="96" />
&nbsp;&nbsp;&nbsp;
<img src="App/Assets.xcassets/AppIcon.appiconset/Icon-Dark.png" alt="Solis App Icon (Dark)" width="96" />

# Solis

**Tangible Time, Focus & Ambient Light Sculptor for iPadOS 27**

Built with Swift 6 strict concurrency, custom Metal stitchable shaders, Liquid Glass, procedural `AVAudioEngine` synthesis, `CoreMotion` tilt lighting, Apple Pencil Pro interactions, and iPadOS 27 App Intents.

</div>

---

## Sculptural Instruments

Solis replaces digital countdown stress with three physical light instruments rendered directly in Metal (`[[ stitchable ]]`) over a continuous 24-hour astronomical solar atmosphere:

| Helios Sundial | Vitro Hourglass | Tide Horizon |
| :---: | :---: | :---: |
| <img src="docs/screenshots/workspace-helios.png" alt="Helios Sundial" width="260" /> | <img src="docs/screenshots/workspace-vitro.png" alt="Vitro Hourglass" width="260" /> | <img src="docs/screenshots/workspace-tide.png" alt="Tide Horizon" width="260" /> |
| Carved travertine strata, 12 incised ticks, recessed progress arc, and feathered gnomon shadow driven by solar azimuth & elevation. | Blown optical glass vessel with Fresnel chromatic rim dispersion, tilt-shifted meniscus, flowing filament, and floor caustics. | Solar orb and four layered coastal harmonic swells with sun-glitter paths that gently recede as your session nears completion. |

---

## Interactive Experience & iPadOS 27 Craft

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/onboarding-frosted-veil.png" alt="Light Awakes Frosted Glass Veil" width="320" /><br />
      <strong>1 · Interactive Frosted Veil Reveal</strong><br />
      <sub>Part fluted frosted glass via <code>distortionEffect</code> and <code>colorEffect</code> shaders to awaken daylight.</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/onboarding-choose-matter.png" alt="Choose Your Matter" width="320" /><br />
      <strong>2 · Tactile Matter & Dial Onboarding</strong><br />
      <sub>Scrub magnetic 5-minute detents, select your medium, and order today's ritual queue.</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/workspace-active-focus.png" alt="Active Focus Session" width="320" /><br />
      <strong>3 · Receding Liquid Glass Workspace</strong><br />
      <sub>Monotonic <code>ContinuousClock</code> timer with receding dial ticks and quiet Liquid Glass transport controls.</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/workspace-landscape.png" alt="Landscape iPadOS Workspace" width="320" /><br />
      <strong>4 · Adaptive Orientation & Multitasking</strong><br />
      <sub>Scales fluidly across Portrait, Landscape, Split View, and Stage Manager windows.</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/daily-rhythm.png" alt="Daily Rhythm Sheet" width="320" /><br />
      <strong>5 · Daily Rhythm Queue</strong><br />
      <sub>SwiftUI 27 <code>.reorderable()</code> non-List collection with <code>.swipeActionsContainer()</code> and item-bound dialogs.</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/light-log.png" alt="Light Log 14-Day Rings" width="320" /><br />
      <strong>6 · Light Log & Solar Rings</strong><br />
      <sub>Fourteen-day focus rings and chronological session records stored atomically offline.</sub>
    </td>
  </tr>
</table>

---

## Technical Highlights

- **24-Hour Solar Atmosphere (`App/SolisCore/SolarPositionCalculator.swift`)**
  - Smoothstep interpolation across astronomical solar anchors (*Night*, *Dawn*, *Morning*, *Zenith*, *Afternoon*, *Golden Hour*, *Dusk*).
  - Dynamic luminance-polarity ink calculation guaranteeing WCAG AA/AAA text contrast across every minute of the day.
- **Zero-Asset Metal Rendering (`App/SolisShaders/`)**
  - Four custom `[[ stitchable ]]` shaders (`StoneGrainAndShadow.metal`, `OpticalGlassCaustics.metal`, `TideHorizon.metal`, `FrostedVeilReveal.metal`) with premultiplied alpha compositing and automatic `accessibilityReduceMotion` pausing.
- **Procedural Audio & Tactile Physics (`App/SolisSensory/`)**
  - Real-time `AVAudioEngine` + `AVAudioSourceNode` synthesis for wooden/stone dial clicks, 432 Hz singing-bowl completion chimes, and pink/brown-noise *Soft Rain*, *Warm Hearth*, and *Alpine Wind* soundscapes — zero bundled audio files.
  - `CoreMotion` attitude specular highlights with pointer-hover fallback (`onContinuousHover`) and Apple Pencil Pro squeeze / double-tap radial palette (`PencilPaletteOverlay`).
- **iPadOS 27 App Intents & Spotlight (`App/SolisIntents/`)**
  - `RitualEntity` (`IndexedEntity`) & `RitualEntityQuery` (`EntityStringQuery`, `IndexedEntityQuery`) for system Spotlight search.
  - `StartFocusRitualIntent` (`UndoableIntent`), interactive `CurrentFocusSnippetIntent` (`SnippetIntent`), `TogglePauseFocusIntent`, `ExtendFocusFiveMinutesIntent`, and Siri `SolisShortcuts`.

---

## Project Structure

```text
├── App/
│   ├── App.swift                       # App entry point & AppDependencyManager registration
│   ├── ContentView.swift               # Onboarding vs. Workspace root coordinator
│   ├── SolisCore/                      # Solar calculator, ContinuousClock timer, RitualStore
│   ├── SolisShaders/                   # Stitchable Metal shaders & SwiftUI shader surfaces
│   ├── SolisSensory/                   # Procedural AVAudioEngine, haptics, CoreMotion tilt
│   ├── SolisUI/                        # Onboarding, Workspace, Scrubber, Rhythm, Light Log, Settings
│   └── SolisIntents/                   # App Intents, IndexedEntityQuery, Interactive Snippets
├── SolisTests/                         # Swift Testing unit suites (Solar, Timer, Store, Intents)
├── SolisUITests/                       # Out-of-process AppIntentsTesting UI test bundle
└── New Project.xcodeproj/              # Xcode project targeting iPadOS 27.0 & Swift 6.0
```

---

## Requirements & Running Tests

- **Platform:** iPadOS 27.0+ (Simulator or iPad)
- **Toolchain:** Xcode 27.2+, Swift 6.0 (Strict Concurrency)

Open `New Project.xcodeproj` in Xcode (or build/test via CLI on an iPadOS 27 simulator):

```bash
xcodebuild test \
  -project "New Project.xcodeproj" \
  -scheme "New Project" \
  -destination "platform=iOS Simulator,name=iPad Pro 13-inch (M5)"
```
