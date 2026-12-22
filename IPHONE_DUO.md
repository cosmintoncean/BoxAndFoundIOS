# Box & Found on iPhone Duo — a proposal

The iPhone Duo shipped on 23 October 2026: a 7.6-inch inner display, a 5.4-inch
outer one, running iOS 27. This is a proposal for what this app should become
on it, and an argument about how little of it is new work.

Nothing here is implemented. The toolchain section at the end says why not yet.

## The claim

**This is a size-class problem, not a hinge problem.**

That is worth stating up front because the third-party writing about the Duo
says otherwise. Blog posts and example repositories describe an `ArrangementView`
with split and overlay styles, an `onHingeChange` modifier reporting
`.closed` / `.partiallyOpen` / `.fullyOpen` plus a continuous angle, and a
`GeometryProxy.reservedRegions(kind:options:layoutDirectionBehavior:)`. Apple's
own Tech Talk, *Prepare your app for iPhone Duo*, names none of them — no
`ArrangementView`, no hinge API of any kind, no angle. Either those posts
document something Apple has not published, or they are inventing plausible
names. Until the SDK headers say otherwise, this proposal treats them as not
existing, and nothing below depends on one.

What Apple does say is simpler and better for us:

| Posture | Horizontal | Vertical |
| --- | --- | --- |
| Outer display, portrait | compact | regular |
| Outer display, landscape | compact | compact |
| Inner display | **regular** | **regular** |

The outer display "behaves like other iPhone models". The inner display is
regular in both axes — which is to say it is, as far as SwiftUI is concerned,
an iPad. We already know how to lay out for that, and `NavigationSplitView`
already does the hard part: Apple states that its columns "collapse to single
stack navigation" when the device is closed and "appear both tiled and as
overlays" when it is open. Folding and unfolding is a size-class change, and
SwiftUI handles it.

## What happens today if we ship nothing

The app runs unmodified. Closed, it uses the space left of the status bar and
camera. Open, it gets "a familiar size and aspect ratio" — meaning iOS scales
our compact-width layout up rather than giving us the canvas. The app resizes
when the device is opened or closed, and Apple is explicit that this happens
even for apps declaring `UIRequiresFullScreen`.

So the failure mode is not a crash or a broken screen. It is a £1,999 phone
showing a box list laid out for a 6-inch one, with a room map — already the
screen most starved of space here — letterboxed into a column down the middle.

One piece of good news: `TagFlow`, the custom `Layout` behind the tag bar,
wraps on whatever width it is proposed. It gets wider and fits more chips per
row with no changes at all. The thing that was hardest to get drawing on a
phone is the thing that needs the least work here.

## The two-column inventory

`InventoryView` is one `NavigationStack(path: [Route])` with a typed `Route`
enum the view owns. That is close to the best possible starting point: the
whole navigation state is already an array of values, so becoming a
`NavigationSplitView` is a change to how the path is presented, not to what it
means.

**Sidebar:** the box list as it is — household switcher, search field, tag bar,
boxes grouped by room.

**Detail:** whatever `path.last` resolves to.

The reason this matters for *this* app specifically, rather than being
general-purpose iPad advice, is that the core loop is comparative. "Which box
is the scarf in?" is answered by scanning the list, opening a box, not finding
it, going back, and opening another. On a folded phone that is
push-pop-push-pop, and the list reloads its scroll position each time. Unfolded
with a persistent sidebar, the list stays put and only the detail swaps. That
is the single largest win available and it costs one view type.

**Rooms stay as sections, not a third column.** A household has three to eight
rooms, and giving a dedicated column to five rows wastes more space than
drilling through them costs. The data model has a deeper hierarchy than that
— household, room, place, box, item — but the hierarchy is not the navigation.

## Where the inner display actually changes the product

Three screens get meaningfully better rather than merely larger.

**The room map, beside the list.** The map draws one room to scale with a token
per box. Today it is a pushed screen, so the map and the list are never on
screen together. Side by side, selection becomes bidirectional: tapping a row
highlights that box's token, tapping a token selects the row. "Where is this
box, physically" stops being a navigation and becomes a glance. This is the
clearest case in the app for the extra width, and it is the screen that has
suffered most from not having it.

**The storage tree, as an outline.** Nested storage — a wardrobe in the attic
holding a box holding things — is currently navigated one level per push, via
the `storage(StorageTarget)` route. A sidebar is where a tree belongs:
`DisclosureGroup` rows that expand in place, so the whole shape of a room's
storage is visible at once instead of being reconstructed by drilling and
backing out. The tree is the feature the Android client taught us to build, and
it is the one most obviously misrepresented by a stack of full-screen pushes.

**The box editor, split.** The editor is already taller than a phone; the
screenshot tour needs two shots to cover it. Its sections divide cleanly: what
the box *is* — name, room, icon, photo, tags — against what is *in* it. Those
become two columns inside the detail pane. The item list is the half that grows
without limit, so it gets the side that scrolls.

## The outer display: do nothing, then add one thing

The outer display is compact-width portrait. Our existing layout is already
correct for it, and the right amount of work is none.

The one exception is Apple's suggestion to support landscape there, because
people "may want to set the phone down like a tent". For most apps that is a
shrug. For this one it is a real use case: packing a box is a two-handed job,
and a propped-up phone showing the current box's item list — large text, tap a
row to tick it off — is the state someone actually wants while filling it. That
is a product idea rather than a layout change, and I would not build it until
the layout work above is done, but it is the most Duo-specific feature this app
could have.

## The APIs worth adopting, and the ones to ignore

Only two of the new APIs earn their place here.

**`ReservedRegion`** (SwiftUI; `UIViewReservedRegion` in UIKit), new in
iOS 27.1. It positions UI outside the safe area without colliding with system
UI. Exactly one screen here needs it: the room map, which is the only thing in
the app that paints edge-to-edge geometry and therefore the only thing that can
collide with the camera housing on the inner display. Everything else lives in
a `Form` or a `List` and is already inset correctly.

**`ConcentricRectangle`** (SwiftUI; `UICornerConfiguration` in UIKit),
from iOS 26. Box photos and surface cards currently use
`.rect(cornerRadius: 12)` — a fixed radius that will not sit concentrically
inside the Duo's corners. This is cosmetic and cheap, and it improves the
existing iPhone build too.

Two more Apple names, both declined for now. `TabView`'s
`.defaultTabBarPlacement(.sidebar)` is for apps with tabs, and this app has
none — it has one stack and a toolbar. And `UIScreen.main` is going to be
deprecated in favour of `window?.windowScene?.screen`; we do not use it, so
there is nothing to fix.

## What it costs, and the actual blocker

The deployment target is not the problem. It is iOS 17.0, and both APIs above
sit behind an `if #available` check; nothing needs raising.

**The toolchain blocks one item, and only one.** The workflow runs `macos-26`,
which carries Xcode 26. `ReservedRegion` is iOS 27.1, and Apple states the
full-screen experience requires Xcode 27.1, so that part cannot be built here
yet — and not by changing a label either: GitHub publishes no macOS 27 runner
image at the time of writing. `macos-26` *is* `macos-latest`. So `ReservedRegion`
waits on GitHub shipping an image, which is outside this project's control.

What that leaves is better news than it sounds. `NavigationSplitView`, size
classes and `ConcentricRectangle` are all iOS 16–26 and build on Xcode 26
today. The large win — a persistent list beside the detail — is not blocked at
all; only the room map's edge-to-edge inset is. The map can keep using
`safeAreaInsets` until the image exists, which is what it does now.

Two consequences worth planning for rather than discovering:

- **The gallery grows.** The screenshot tour photographs thirteen screens in
  light and dark. Covering the Duo means a third pass on the Duo simulator for
  the inner display, in both appearances. At a 10x billing multiplier that is
  not a rounding error, and it probably argues for the split CI has needed
  anyway — a cheap unit pass on every push, the expensive visual pass on
  demand.
- **Fold-mid-edit is the one real risk.** `BoxEditorView` holds unsaved form
  state — a typed name, a half-written tag, a picked photo not yet uploaded.
  Folding the device resizes the app, and the question of whether SwiftUI
  preserves that state across the resize is the single thing most worth
  checking on the simulator before anything ships. Everything else degrades
  gracefully; this one loses someone's typing. Apple's guidance says nothing
  about continuity mid-task, so it has to be measured.

## Recommended order

1. **`ConcentricRectangle`** on the photo and card corners. Cheapest, helps
   every device, needs no new runner.
2. **`NavigationSplitView`** for the inventory. The large win, the one the
   existing `Route` enum has already paid for, and — now that the runner
   question is settled — not blocked by anything.
3. **The map beside the list**, with selection going both ways.
4. **The storage outline** in the sidebar.
5. **The split box editor.**
6. **Fold-mid-edit testing**, continuously from step 2 onward rather than at the
   end.
7. **`ReservedRegion`** on the map, once a runner image carries Xcode 27.1.
8. **Tent mode**, if the rest has landed and it still seems as good an idea as
   it does now.

Step 1 is mechanical. Step 2 is where the product changes, and nothing before
step 7 is waiting on Apple or GitHub.

## What this proposal is not

It does not touch the domain or data layers. Nothing above changes a
repository, a presenter's intents, or what a view state carries — the whole
proposal lives in the view layer, which is what the MVP split was for. A
presenter that computes a box list does not know or care whether the list is a
sidebar.

## Sources

Apple's Tech Talk is the only source treated as authoritative here; the rest
are what prompted checking it.

- [Prepare your app for iPhone Duo — Apple Developer](https://developer.apple.com/videos/play/tech-talks/111461/)
- [Apple unveils iPhone Duo — Apple Newsroom](https://www.apple.com/newsroom/2026/09/apple-unveils-iphone-duo/)
- [Apple announces foldable iPhone Duo — MacRumors](https://www.macrumors.com/2026/09/09/apple-announces-foldable-iphone-duo/)
- [Fold the phone: Apple's new CEO unveils a foldable iPhone — NPR](https://www.npr.org/2026/09/09/nx-s1-5961487/apple-duo-foldable-iphone-john-ternus)
- [iPhone Duo by Examples — community repository](https://github.com/artemnovichkov/iPhone-Duo-by-Examples)
  (one source of the unverified API names above)
