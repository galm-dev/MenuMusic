# Claude Design prompt — premium MenuMusic UI

You are a senior macOS product designer and SwiftUI design engineer. Redesign and implement the visual experience of **MenuMusic**, a native macOS 15+ menu bar controller for Spotify.

The current product is functionally solid but visually feels like an early prototype. Use the attached screenshot as the **before** state. Your job is to turn it into a premium, calm, highly crafted macOS utility while preserving every behavior that already works.

Do not ask me design questions. Audit the current state, choose one strong visual direction, explain it briefly, and implement it.

## Product intent

MenuMusic is for someone who works for hours on a Mac and wants to control Spotify without switching windows. It should feel:

- native to macOS, but not like a copy of Control Center;
- compact, confident and intentional;
- premium through hierarchy, spacing, typography, materials and interaction polish — not through decoration;
- quiet enough to live in the menu bar all day;
- original, without copying Tuneful, Spotify, Apple Music, Raycast or any other product pixel-for-pixel.

The emotional target is: **a small tool that feels finished, expensive and trustworthy**.

## Current UI problems to solve

The attached screenshot exposes the main issues:

- the metadata header is small while a very large empty vertical area dominates the popover;
- artwork, metadata, progress and playback controls do not read as one coherent “now playing” composition;
- visual hierarchy is weak: primary, secondary and utility actions have similar weight;
- playback controls feel detached and generic;
- the two volume rows are functional but resemble form fields rather than part of a media experience;
- the footer looks unfinished and the `Open Spotify` button is visually too heavy for a secondary action;
- spacing is inconsistent and makes the product feel assembled rather than designed;
- the interface is almost entirely gray, yet adding Spotify green everywhere would also be the wrong solution;
- the current fixed-height composition wastes space instead of feeling intentionally spacious;
- hover, pressed, focus, disabled and seeking states need a coherent visual language.

Fix these causes, not just the symptoms.

## Functional baseline that must be preserved

The redesign must keep all existing behavior intact:

1. A 360-point-wide transient menu bar popover.
2. Album artwork loaded from Spotify, with a polished fallback when unavailable.
3. Track title up to two lines, artist and album each up to one line.
4. Playing, paused, idle, Spotify-not-running, permission-required and transient-error states.
5. A seekable playback progress control with current time and duration.
6. Stable seeking: the draft position stays visible while dragging and only one seek is sent on release.
7. Previous, play/pause and next controls, with play/pause as the primary action.
8. Separate, clearly labelled volume controls for `Spotify` and the current Mac output device.
9. Disabled system-volume presentation when the output device does not expose writable volume.
10. `Open Spotify`, `Show Mini Player`, `Settings` and `Quit` actions.
11. A compact Spotify-volume HUD anchored below the menu bar item while scrolling.
12. A horizontal 320-point mini player using the same playback state.
13. Accessibility labels, keyboard focus, help text and meaningful disabled states.
14. Light mode, dark mode, Increase Contrast, Reduce Transparency and Reduce Motion.

Direct menu bar interactions already work and must not be redesigned away:

- primary click opens the popover;
- secondary click opens the context menu;
- middle click toggles play/pause;
- mouse buttons 4 and 5 go previous/next;
- vertical mouse/trackpad scrolling adjusts Spotify volume;
- horizontal two-finger swipe goes previous/next.

## Architecture and implementation constraints

- Native Swift 6, SwiftUI and AppKit, deployment target macOS 15.
- Preserve `PlaybackStore` as the single source of truth.
- Preserve the existing playback provider, Core Audio service and command semantics.
- Treat this as a presentation-layer redesign, not a product-scope expansion.
- No OAuth, Spotify Web API, like button, queue, lyrics, search or library management.
- No private APIs, event injection, screen capture or Accessibility permission.
- No third-party UI framework, custom font, web view or remote design-system dependency.
- Use SF Symbols, system typography, semantic colors and public macOS materials.
- The only network-loaded visual remains the HTTPS artwork URL already supplied by Spotify.
- Do not break the debug UI host used for visual inspection.
- Do not change the status item identity, installation behavior or permissions.
- Prefer small reusable presentation components and tokens over a monolithic view, but do not create an abstract design-system framework for one popover.
- The result must compile as a real macOS app. Do not stop at a mockup or pseudo-code.

## Visual direction

Create a dense but breathable composition with a clear top-to-bottom rhythm:

1. **Now playing header** — artwork and metadata should feel like a single hero unit. Artwork may influence a very subtle accent or ambient tint, but text contrast must stay reliable and the UI must still work when no dominant color is available.
2. **Progress** — visually connected to the now-playing information, with restrained time labels and a clear seeking state.
3. **Playback controls** — centered and confident. Play/pause is the unmistakable primary control; previous/next are quieter but still have generous hit targets and strong hover feedback.
4. **Audio section** — Spotify and Mac output remain visibly distinct. Make the rows compact, aligned and easy to scan. Device-name truncation must feel intentional. Percentages should use monospaced digits.
5. **Footer** — secondary and low-noise. Opening Spotify should not compete with playback. The overflow action must feel native and discoverable.

The popover should adapt to content and avoid the large dead zone visible in the screenshot. A normal playing state should likely feel closer to a carefully composed 400–460 points in height, but use the content and macOS conventions to determine the final height rather than forcing empty space.

Premium does **not** mean:

- excessive glass, blur, glow, gradients or shadows;
- neon Spotify green across the entire interface;
- oversized album art that makes controls secondary;
- an iOS card transplanted onto macOS;
- a generic web dashboard;
- tiny low-contrast text;
- custom controls that lose keyboard or VoiceOver behavior;
- decorative animation that delays commands.

Use accent color sparingly for active playback, progress or focus. Artwork-derived color should be subtle, bounded and optional. The interface must remain excellent in grayscale.

## Interaction quality

Specify and implement these states consistently:

- default, hover, pressed and keyboard-focused buttons;
- playing versus paused primary control;
- enabled and disabled sliders;
- normal progress versus active seeking;
- volume at zero, low, medium and high;
- artwork loading and artwork failure;
- long Japanese/Latin titles, long artist names and long Bluetooth device names;
- inline transient error without destroying the current hierarchy.

Animations should generally be 120–220 ms, interruptible and disabled or reduced when Reduce Motion is enabled. State changes should never block the actual playback command.

All interactive targets should be comfortably clickable on macOS. Preserve native keyboard behavior and visible focus. Do not communicate state using color alone.

## Surfaces to redesign as one family

### Main popover

This is the priority. Deliver the full playing state plus all empty/error/permission states. Ensure the arrow, system popover frame and 360-point width still feel intentional with the internal layout.

### Spotify volume HUD

Make the 238 × 64 HUD feel like a compact sibling of the main popover. It must show Spotify identity, volume icon, progress and percentage, update immediately, and remain readable over light or dark desktop content.

### Mini player

Keep the existing horizontal 320-point concept, but bring its typography, artwork treatment, controls, progress and material into the same design language. It should feel complete, not like the popover compressed at random.

### Empty and permission states

Use the same tokens and visual voice. They should be reassuring and concise, not generic settings screens. Permission copy remains privacy-forward and must not imply broader access than Spotify Automation.

## Design-system output

Define a compact set of implementation-ready tokens, including:

- spacing scale;
- corner radii;
- artwork sizes;
- type roles and weights;
- primary, secondary and tertiary foreground treatments;
- material/background strategy for normal, Increase Contrast and Reduce Transparency modes;
- accent usage;
- control hit areas;
- separators and borders;
- animation durations and curves.

Use semantic names and native values. Avoid a large token inventory.

## Required deliverables

Work in this order and complete every step:

1. **Audit:** Give a concise diagnosis of why the current screenshot feels amateur, ranked by impact.
2. **Direction:** State one clear visual concept in 3–6 principles. Do not present several competing directions.
3. **Layout specification:** Describe the final hierarchy, dimensions, spacing and behavior for the popover, HUD and mini player.
4. **State matrix:** Cover playing, paused, idle, unavailable, permission required, transient error, disabled system volume, loading artwork and long text.
5. **Implementation:** Modify the SwiftUI presentation layer with production-quality code while preserving existing APIs and behaviors.
6. **Visual verification:** Build the debug UI host and inspect the result at 100% scale in dark and light appearance. Check at least one long Japanese title and one long output-device name.
7. **Interaction verification:** Verify progress dragging, playback buttons, both volume sliders, menus, focus order, disabled states and Reduce Motion/Transparency behavior.
8. **Handoff:** Summarize the components and tokens introduced, files conceptually affected, tradeoffs made and any remaining visual risks.

## Acceptance criteria

The redesign is successful only if:

- the large accidental empty area is gone;
- the user can identify track, progress and primary playback action within one glance;
- Spotify volume and Mac output volume cannot be confused;
- the main action has stronger hierarchy without becoming visually loud;
- long metadata and device names do not distort the layout;
- every current command remains available and behaves exactly as before;
- the three surfaces clearly belong to the same product family;
- the UI is equally intentional in light and dark mode;
- accessibility and native macOS behavior are preserved;
- the result compiles and can be inspected through the existing UI test host;
- the result feels crafted rather than merely “styled.”

Use the existing MVP spec as the behavioral source of truth. If a visual idea conflicts with a stabilized interaction, preserve the interaction and adapt the visual design around it.
