# Box & Found for iOS

[![Build](https://github.com/cosmintoncean/BoxAndFoundIOS/actions/workflows/ios.yml/badge.svg)](https://github.com/cosmintoncean/BoxAndFoundIOS/actions/workflows/ios.yml)
![Swift 6.0](https://img.shields.io/badge/Swift-6.0-F05138.svg)
![iOS 17+](https://img.shields.io/badge/iOS-17%2B-1575F9.svg)
![License](https://img.shields.io/badge/license-All%20rights%20reserved-lightgrey.svg)

A native iOS app for keeping track of everything you store, wherever you store
it.

Box & Found helps households organise physical belongings, track storage
locations, and keep an inventory of what is inside every box.

This repository contains the native SwiftUI client. It integrates with the
existing Box & Found platform, sharing accounts, inventory and household data
across web, Android and iOS — so a box packed on a phone is the same box in a
browser.

## Features

- **Household inventory** — organise boxes, rooms and belongings.
- **Nested storage** — a room holds wardrobes, shelves and drawers; those hold
  boxes, and boxes hold things. Anything can also sit loose in a room or a
  container, the way a bike leans against a garage wall.
- **Search** — find stored items without opening every box.
- **Tags** — label boxes and items, and narrow the list to one label.
- **Item tracking** — keep track of items borrowed or temporarily taken out.
- **Room maps** — see where a box physically sits in a room, drawn from the
  plan made on the web.
- **Photos** — attach pictures to boxes and their contents.
- **Households** — share an inventory with other household members.
- **Invitations** — join households using invitation codes.
- **Notifications** — updates and reminders about shared items, including
  asking someone for something back.
- **Authentication** — email and password, Sign in with Apple, Google and
  Facebook, with password reset.

## Project status

The application is under active development.

| Area | Status |
| --- | --- |
| Authentication | Complete |
| Inventory and search | Complete |
| Box and item management | Complete |
| Nested storage and containers | Complete |
| Household sharing and invitations | Complete |
| In-app notifications and reminders | Complete |
| Tags | Viewing and filtering complete; editing in progress |
| Room maps | Viewing supported; editing planned |
| Push notifications | Planned |
| Premium subscriptions | Not yet implemented |
| Offline cache and account deletion | Planned |
| App Store release | Planned |

## Technology

- Swift 6
- SwiftUI
- iOS 17+
- Supabase — authentication, database, storage and realtime
- XcodeGen
- Swift Testing, and XCTest for the UI suite

## Architecture

MVP, with the layers held apart by what each is allowed to import. The domain
layer holds the entities and rules and imports nothing but `Foundation`. The
data layer is the only one that knows Supabase exists, and trades in domain
types at its boundary. The presentation layer is one presenter per screen, one
UI model per presenter, and a passive view that draws it — the view owns no
state and sends every action back as an intent, so a whole screen's behaviour
is testable by calling methods and reading a view state.

`DEVELOPMENT.md` covers this properly, including why the presenter looks the
way it does under SwiftUI.

## Getting started

**Requirements**

- macOS with Xcode 26
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)
- A Supabase project, for its URL and anon key

**Steps**

1. Clone the repository.

   ```sh
   git clone https://github.com/cosmintoncean/BoxAndFoundIOS.git
   cd BoxAndFoundIOS
   ```

2. Install XcodeGen.

   ```sh
   brew install xcodegen
   ```

3. Copy the configuration template.

   ```sh
   cp Config/Secrets.xcconfig.example Config/Secrets.xcconfig
   ```

4. Fill in `Config/Secrets.xcconfig` — at minimum `SUPABASE_URL` and
   `SUPABASE_ANON_KEY`. The file is gitignored, and its comments explain each
   value, including why the URL is written around a `SLASH` variable.

5. Generate the Xcode project.

   ```sh
   xcodegen generate
   ```

6. Open it and run.

   ```sh
   open BoxAndFound.xcodeproj
   ```

The project is generated from `project.yml`, so `BoxAndFound.xcodeproj` is
never committed. If a `.pbxproj` ever shows up in a diff, XcodeGen has been
bypassed — run step 5 instead.

## Testing

GitHub Actions builds and tests the app on macOS runners. The suite is
currently 286 unit tests and 26 UI tests that drive the real screens in a
simulator, so it catches a view that will not render or a navigation
destination that never fires, not only a presenter that computes the wrong
thing.

Every run also uploads a gallery: a screenshot of each screen in both light and
dark appearance, plus a recording of the test run.

## Documentation

`DEVELOPMENT.md` holds the engineering notes — the architecture, the decisions
already taken, the milestones, and the constraints this project is built under.

`IPHONE_DUO.md` is a design proposal for the app on Apple's foldable: what the
larger display should change, and what it deliberately should not.

## Contributing

This repository is published for reference. It is not accepting issues or pull
requests.

## License

Copyright © 2026 Cosmin Toncean. All rights reserved.

The source is published so it can be read. It is not licensed for reuse,
redistribution or derivative works. See [LICENSE](LICENSE).

## Links

- [Box & Found](https://boxandfound.net)
