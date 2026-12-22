import XCTest

/// Drives the real app in a simulator against in-memory fixtures.
///
/// XCTest rather than Swift Testing: `XCUIApplication` is still an XCTest
/// citizen, and the runner lifecycle is built around `XCTestCase`.
///
/// These exist to catch what a presenter test structurally cannot — a view
/// tree that will not render, a navigation destination that never fires, a
/// button disabled when it should not be. They say nothing about how anything
/// *looks*; that is what `ScreenshotTourTests` is for.
final class InventoryFlowUITests: UITestCase {

    func testSignedInLaunchLandsOnTheInventory() {
        let app = launch()

        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")
        XCTAssertTrue(app.staticTexts["Tools"].exists)
        XCTAssertTrue(app.staticTexts["Spare Box"].exists)

        // Room headings come from the grouping, so their presence proves the
        // sections were built rather than a flat list rendered.
        XCTAssertTrue(app.staticTexts["Attic"].exists)
        XCTAssertTrue(app.staticTexts["Garage"].exists)
        XCTAssertTrue(app.staticTexts["No room"].exists)
    }

    func testCountsAndLocationsAreOnTheRows() {
        let app = launch()
        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")

        XCTAssertTrue(app.staticTexts["2 items"].exists)
        XCTAssertTrue(app.staticTexts["Top shelf"].exists)
        XCTAssertTrue(app.staticTexts["Empty"].exists, "The empty box should say so")
    }

    func testOpeningABoxShowsItsItems() {
        let app = launch()
        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")

        app.staticTexts["Winter Clothes"].tap()

        assertVisible(app.staticTexts["Scarf"], "The detail screen never pushed")
        XCTAssertTrue(app.staticTexts["Gloves"].exists)
        XCTAssertTrue(app.buttons["Edit"].exists, "Edit should be offered once the box has loaded")
    }

    /// The round trip a presenter test cannot do: a write, and the list saying
    /// something different afterwards.
    func testTakingAnItemShowsUpBackOnTheList() {
        let app = launch()
        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")
        app.staticTexts["Winter Clothes"].tap()

        assertVisible(app.staticTexts["Scarf"], "The detail screen never pushed")
        app.staticTexts["Scarf"].tap()

        app.navigationBars.buttons.element(boundBy: 0).tap()

        assertVisible(app.staticTexts["1 taken"], "Taking an item did not reach the list")
    }

    func testSearchNarrowsTheList() {
        let app = launch()
        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")

        let field = app.searchFields.firstMatch
        assertVisible(field, "No search field")
        field.tap()
        field.typeText("hammer")

        // Found by an item rather than by its own name, so the row has to say
        // why it survived.
        assertVisible(app.staticTexts["Matches: Hammer"], "The match note never appeared")
        XCTAssertFalse(app.staticTexts["Winter Clothes"].exists, "A non-match stayed on screen")
    }

    /// The bar is a row of buttons over a list that has to react to them —
    /// the kind of wiring a presenter test cannot check.
    func testTappingATagNarrowsTheList() {
        let app = launch()
        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")
        XCTAssertTrue(app.staticTexts["Tools"].exists)

        app.buttons["winter"].tap()

        // Polled rather than asserted outright: the list redraws a frame or
        // two after the tap.
        let deadline = Date().addingTimeInterval(timeout)
        while app.staticTexts["Tools"].exists && Date() < deadline {
            usleep(200_000)
        }
        XCTAssertFalse(app.staticTexts["Tools"].exists, "An untagged box survived the filter")
        XCTAssertTrue(app.staticTexts["Winter Clothes"].exists, "The tagged box was filtered out")
    }

    func testCreatingABoxAddsItToTheList() {
        let app = launch()
        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")

        app.buttons["New box"].tap()

        let name = app.textFields["Name"]
        assertVisible(name, "The editor never pushed")
        name.tap()
        name.typeText("Camping Gear")

        let newItem = app.textFields["Add an item"]
        XCTAssertTrue(
            scroll(to: newItem, in: app),
            "The add-an-item field never came into view"
        )
        newItem.tap()
        newItem.typeText("Tent")
        app.buttons["Add"].tap()

        // The save button lives in the toolbar, so it stays put however far
        // the form has been scrolled.
        app.buttons["Create box"].tap()

        assertVisible(app.staticTexts["Camping Gear"], "The new box never reached the list")
        XCTAssertTrue(app.staticTexts["1 item"].exists, "Its item did not save with it")
    }

    /// The whole round trip for a tag: typed in the editor, written, and back
    /// out in the bar the box list filters by.
    ///
    /// Worth driving end to end rather than unit-testing the presenter alone,
    /// because the write passes through `FixtureInventory.updateBox`, which
    /// rebuilt a `Box` from scratch and silently dropped the column — and
    /// nothing noticed until a test like this one saved a box and watched its
    /// tags disappear.
    func testTaggingABoxReachesTheTagBar() {
        let app = launch()
        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")
        app.staticTexts["Winter Clothes"].tap()
        app.buttons["Edit"].tap()

        let field = app.textFields["e.g. fragile, winter"]
        XCTAssertTrue(scroll(to: field, in: app), "The tag field never came into view")
        field.tap()
        field.typeText("fragile")
        app.buttons["Add tag"].tap()

        assertVisible(app.buttons["Remove tag fragile"], "The chip never appeared in the editor")

        app.buttons["Save changes"].tap()
        assertVisible(
            app.navigationBars["Winter Clothes"],
            "The editor never popped back to the box"
        )

        app.navigationBars.buttons.element(boundBy: 0).tap()
        assertVisible(app.buttons["fragile"], "The new tag never reached the tag bar")
    }

    /// A box with no name cannot be found in a list sorted by name, so the
    /// editor refuses to save one. Worth checking on the real control, since a
    /// disabled button is a common thing to get wrong in a form.
    func testSavingIsRefusedWithoutAName() {
        let app = launch()
        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")

        app.buttons["New box"].tap()
        assertVisible(app.textFields["Name"], "The editor never pushed")

        XCTAssertFalse(app.buttons["Create box"].isEnabled)
    }
}

/// The notification feed, driven the way a person would reach it.
final class NotificationsFlowUITests: UITestCase {

    private func openNotifications(_ app: XCUIApplication) {
        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")
        app.buttons["More"].tap()
        app.buttons["Notifications"].tap()
    }

    func testFeedListsWhatIsThere() {
        let app = launch()
        openNotifications(app)

        assertVisible(app.staticTexts["Cosmin wants the Scarf back"], "The feed never appeared")
        XCTAssertTrue(app.staticTexts["Sam joined Home"].exists)
    }

    /// One unread row in the fixtures, so the button is live on arrival and
    /// dead afterwards — which is the whole behaviour.
    func testMarkAllReadTurnsItselfOff() {
        let app = launch()
        openNotifications(app)

        let markAll = app.buttons["Mark all read"]
        assertVisible(markAll, "No mark-all button")
        XCTAssertTrue(markAll.isEnabled)

        markAll.tap()

        // Polled rather than waited on with an NSPredicate expectation: that
        // API captures the test case itself, which Swift 6 rejects as a
        // non-Sendable value crossing an isolation boundary.
        let deadline = Date().addingTimeInterval(timeout)
        while markAll.isEnabled && Date() < deadline {
            usleep(200_000)
        }
        XCTAssertFalse(markAll.isEnabled, "Mark all read stayed live with nothing left unread")
    }

    func testSettingsListsEveryType() {
        let app = launch()
        openNotifications(app)

        app.buttons["Notification settings"].tap()

        assertVisible(
            app.staticTexts["Someone asks for an item back"],
            "The settings screen never pushed"
        )
        XCTAssertTrue(app.staticTexts["Someone joins a household"].exists)
        XCTAssertTrue(app.staticTexts["Premium is about to expire"].exists)
    }
}

/// Storage as a tree, walked the way a person walks it.
final class StorageFlowUITests: UITestCase {

    func testOpeningARoomShowsWhatIsStoredInIt() {
        let app = launch()
        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")

        app.buttons["Storage in Attic"].tap()

        assertVisible(app.staticTexts["Wardrobe"], "The storage screen never pushed")
        // The hidden holder for a room's own items is never offered as
        // something to open — on screen, those things are simply in the room.
        XCTAssertTrue(app.staticTexts["Stepladder"].exists, "A room's loose items never appeared")
        XCTAssertEqual(
            app.cells.staticTexts.matching(identifier: "Attic").count, 0,
            "The hidden room-items holder was listed as a place"
        )
    }

    /// The write round trip: a container made on this screen, and the screen
    /// saying so afterwards.
    func testMakingAContainerAddsItToTheRoom() {
        let app = launch()
        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")
        app.buttons["Storage in Attic"].tap()
        assertVisible(app.staticTexts["Wardrobe"], "The storage screen never pushed")

        app.buttons["Add"].tap()
        app.buttons["New container"].tap()

        let name = app.textFields["Name"]
        assertVisible(name, "The container sheet never opened")
        name.tap()
        name.typeText("Shelving unit")
        app.buttons["Shelving"].tap()
        app.buttons["Create"].tap()

        assertVisible(app.staticTexts["Shelving unit"], "The new container never reached the list")
    }

    /// The round trip the tree exists for: a box four levels in is still
    /// reachable, and still opens.
    func testOpeningAContainerShowsWhatIsInside() {
        let app = launch()
        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")

        app.buttons["Storage in Attic"].tap()
        assertVisible(app.staticTexts["Wardrobe"], "The storage screen never pushed")
        app.staticTexts["Wardrobe"].tap()

        // Its own item is loose in it; the box inside it is a thing to open.
        assertVisible(app.staticTexts["Winter coat"], "The container never pushed")
        XCTAssertTrue(app.staticTexts["Knitwear"].exists, "The nested box was not listed")

        app.staticTexts["Knitwear"].tap()
        assertVisible(app.staticTexts["Jumper"], "The box would not open from inside a container")
    }
}

/// Adding to a box and moving things between boxes, without the editor.
final class BoxDetailActionsUITests: UITestCase {

    /// The write that used to mean opening the editor, scrolling, typing and
    /// saving. The count on the list is the proof it reached the server.
    func testQuickAddPutsSomethingInTheBox() {
        let app = launch()
        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")
        app.staticTexts["Winter Clothes"].tap()
        assertVisible(app.staticTexts["Scarf"], "The box never opened")

        let field = app.textFields["Add something to this box"]
        XCTAssertTrue(scroll(to: field, in: app), "The quick-add field never came into view")
        field.tap()
        field.typeText("Hat")
        app.buttons["Add to box"].tap()

        assertVisible(app.staticTexts["Hat"], "The new item never appeared in the box")

        // Back out and check the list agrees: a row that only looks added is
        // the failure worth catching here.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        assertVisible(app.staticTexts["3 items"], "The list did not pick up the new item")
    }

    /// Renaming and recounting one item without the editor. The count on the
    /// row is the proof it was written rather than only typed.
    func testEditingOneItemInPlace() {
        let app = launch()
        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")
        app.staticTexts["Winter Clothes"].tap()

        let scarf = app.staticTexts["Scarf"]
        assertVisible(scarf, "The box never opened")
        scarf.press(forDuration: 1.2)

        let edit = app.buttons["Edit item"]
        assertVisible(edit, "The context menu never offered an edit")
        edit.tap()

        let name = app.textFields["Name"]
        assertVisible(name, "The item sheet never appeared")
        name.tap()
        // Deleted a character at a time rather than through the selection
        // menu, which needs a long press to land on a field that is already
        // first responder and is the flakiest thing in XCUITest.
        let existing = (name.value as? String) ?? ""
        name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count))
        name.typeText("Wool scarf")

        // Scarf is one of one in the fixture, so one increment makes it two.
        app.steppers.firstMatch.buttons["Increment"].tap()
        app.buttons["Save item"].tap()

        assertVisible(app.staticTexts["Wool scarf"], "The rename never reached the box")
        XCTAssertTrue(app.staticTexts["×2"].exists, "The new quantity was not written")
    }

    func testMovingAnItemToAnotherBox() {
        let app = launch()
        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")
        app.staticTexts["Winter Clothes"].tap()

        let scarf = app.staticTexts["Scarf"]
        assertVisible(scarf, "The box never opened")
        scarf.press(forDuration: 1.2)

        let move = app.buttons["Move to another box"]
        assertVisible(move, "The context menu never offered a move")
        move.tap()

        // Tools is in the garage; the wardrobe is not offered, because an item
        // goes in a box.
        let target = app.staticTexts["Tools"]
        assertVisible(target, "The move sheet never listed another box")
        XCTAssertFalse(app.staticTexts["Wardrobe"].exists, "A container was offered as a target")
        target.tap()

        assertVisible(
            app.staticTexts["1 item"],
            "The box did not lose the item it gave away"
        )
    }
}

/// Containers on the box list, and the two rules that decide what it shows.
final class ContainersOnTheListUITests: UITestCase {

    /// Browsing shows a room's top level: the wardrobe, and the box beside it
    /// in the room — but not the box inside the wardrobe, which is what the
    /// wardrobe row is for.
    func testBrowsingShowsTheContainerAndNotWhatIsInIt() {
        let app = launch()
        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")

        XCTAssertTrue(app.staticTexts["Wardrobe"].exists, "The container never reached the list")
        XCTAssertFalse(
            app.staticTexts["Knitwear"].exists,
            "A box inside the wardrobe was listed as though it were in the room"
        )
    }

    /// A filter flattens, because a hit three containers deep has to be
    /// reachable without opening all three.
    func testSearchingFindsABoxInsideAContainer() {
        let app = launch()
        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")

        let search = app.searchFields.firstMatch
        assertVisible(search, "The search field never appeared")
        search.tap()
        search.typeText("Knitwear")

        assertVisible(
            app.staticTexts["Knitwear"],
            "A search did not reach a box inside a container"
        )
    }

    /// The row is a way into the tree, not a second way into a box.
    func testTappingAContainerOpensIt() {
        let app = launch()
        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")

        app.staticTexts["Wardrobe"].tap()
        assertVisible(
            app.staticTexts["Winter coat"],
            "The container row did not open the storage level"
        )
    }
}

/// The room map, reached the way a person reaches it.
final class RoomMapFlowUITests: UITestCase {

    func testOpeningAMappedRoomDrawsIt() {
        let app = launch()
        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")

        app.buttons["Map of Attic"].tap()

        // The size note is the proof the layout parsed and projected: it is
        // measured off the saved walls, not read from the box list.
        assertVisible(app.staticTexts["4.0 m × 3.0 m"], "The map never drew")
    }

    /// Most rooms are never drawn, so the empty state is the common case and
    /// has to say where maps come from.
    func testAnUnmappedRoomSaysSo() {
        let app = launch()
        assertVisible(app.staticTexts["Winter Clothes"], "The box list never appeared")

        app.buttons["Map of Garage"].tap()

        let empty = app.staticTexts.containing(
            NSPredicate(format: "label CONTAINS[c] 'has not been mapped'")
        ).firstMatch
        assertVisible(empty, "No empty state for an unmapped room")
    }
}
