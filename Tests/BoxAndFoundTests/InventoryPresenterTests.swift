import Foundation
import Testing
@testable import BoxAndFound

/// A stand-in for the real reads, so the presenter's own logic — resolving the
/// household, grouping, searching, deciding what "empty" means — can be run
/// against fixed data with nothing on the network.
private struct StubInventory: InventoryReading {
    var allHouseholds: [Household] = []
    var allRooms: [Room] = []
    var allBoxes: [Box] = []
    var singleBox: Box?
    var failure: InventoryFailure?

    func households(userID: String) async throws(InventoryFailure) -> [Household] {
        if let failure { throw failure }
        return allHouseholds
    }

    func rooms(householdID: String) async throws(InventoryFailure) -> [Room] {
        if let failure { throw failure }
        return allRooms
    }

    func places(householdID: String) async throws(InventoryFailure) -> [Box] {
        if let failure { throw failure }
        return allBoxes.filter { $0.householdID == nil || $0.householdID == householdID }
    }

    func box(id: String) async throws(InventoryFailure) -> Box {
        if let failure { throw failure }
        guard let singleBox else { throw InventoryFailure.notFound }
        return singleBox
    }
}

private func household(_ id: String, _ name: String) -> Household {
    Household(id: id, name: name, inviteCode: nil, ownerID: nil)
}

private func emptyDefaults() -> UserDefaults {
    UserDefaults(suiteName: "test-\(UUID().uuidString)")!
}


/// Records nudges instead of sending them.
///
/// Passed explicitly everywhere a BoxDetailPresenter is built in these tests:
/// the default would be the real repository, and a unit test that quietly
/// opens a socket is a slow test that fails on a train.
private final class StubNudges: NudgeManaging, @unchecked Sendable {
    var availabilityToReturn: NudgeAvailability = .available
    var pendingToReturn: [Nudge] = []
    var sent: [(itemID: String, recipientID: String, itemName: String, message: String?)] = []
    var failure: NotificationFailure?

    func availability(
        itemID: String,
        now: Date
    ) async throws(NotificationFailure) -> NudgeAvailability {
        if let failure { throw failure }
        return availabilityToReturn
    }

    func send(
        itemID: String,
        boxID: String,
        householdID: String,
        senderID: String,
        recipientID: String,
        itemName: String,
        boxName: String?,
        message: String?
    ) async throws(NotificationFailure) {
        if let failure { throw failure }
        sent.append((itemID, recipientID, itemName, message))
    }

    func pending(
        recipientID: String,
        householdID: String
    ) async throws(NotificationFailure) -> [Nudge] {
        if let failure { throw failure }
        return pendingToReturn
    }

    func dismiss(nudgeID: String) async throws(NotificationFailure) {}
}

@Suite("Inventory presenter")
@MainActor
struct InventoryPresenterTests {

    private func makePresenter(
        _ stub: StubInventory,
        defaults: UserDefaults? = nil
    ) -> InventoryPresenter {
        InventoryPresenter(
            userID: "user-1",
            repository: stub,
            activeHousehold: ActiveHouseholdStore(defaults: defaults ?? emptyDefaults())
        )
    }

    @Test("Opens on a spinner rather than an empty household")
    func startsLoading() {
        #expect(makePresenter(StubInventory()).viewState.content == .loading)
    }

    @Test("Boxes arrive grouped by room, with counts already worded")
    func loadsAndGroups() async {
        let stub = StubInventory(
            allHouseholds: [household("h1", "Home")],
            allRooms: [Room(id: "r1", name: "Garage", householdID: "h1")],
            allBoxes: [
                Box(id: "b1", name: "Tools", location: "Shelf", roomID: "r1", items: [
                    BoxItem(id: "i1", name: "Hammer"),
                    BoxItem(id: "i2", name: "Saw", isTaken: true),
                ]),
                Box(id: "b2", name: "Spare"),
            ]
        )
        let presenter = makePresenter(stub)
        await presenter.appeared()

        let state = presenter.viewState
        #expect(state.title == "Home")
        #expect(!state.isHouseholdSwitcherVisible)
        #expect(state.isSearchVisible)

        guard case .sections(let sections) = state.content else {
            Issue.record("Expected sections, got \(state.content)")
            return
        }
        #expect(sections.map(\.title) == ["Garage", "No room"])

        let tools = sections[0].boxes[0]
        #expect(tools.name == "Tools")
        #expect(tools.itemCount == "2 items")
        #expect(tools.takenNote == "1 taken")
        #expect(tools.location == "Shelf")
        #expect(tools.matchNote == nil)
    }

    @Test("A household with no boxes says so, and hides the search field")
    func emptyHousehold() async {
        let presenter = makePresenter(StubInventory(allHouseholds: [household("h1", "Home")]))
        await presenter.appeared()

        #expect(presenter.viewState.content == .empty(message: InventoryCopy.noBoxes))
        #expect(!presenter.viewState.isSearchVisible)
    }

    @Test("No households at all is a different message from no boxes")
    func noHouseholds() async {
        let presenter = makePresenter(StubInventory())
        await presenter.appeared()
        #expect(presenter.viewState.content == .empty(message: InventoryCopy.noHouseholds))
    }

    @Test("A failed read offers a retry rather than an empty household")
    func failureIsNotEmptiness() async {
        let presenter = makePresenter(StubInventory(failure: .network))
        await presenter.appeared()

        #expect(presenter.viewState.content
            == .failed(message: InventoryCopy.message(for: .network)))
        #expect(!presenter.viewState.isSearchVisible)
    }

    @Test("Searching narrows the list and says why a box survived")
    func searchExplainsItself() async {
        let stub = StubInventory(
            allHouseholds: [household("h1", "Home")],
            allBoxes: [
                Box(id: "b1", name: "Winter", items: [BoxItem(id: "i1", name: "Gloves")]),
                Box(id: "b2", name: "Books"),
            ]
        )
        let presenter = makePresenter(stub)
        await presenter.appeared()
        presenter.searchChanged("glov")

        guard case .sections(let sections) = presenter.viewState.content else {
            Issue.record("Expected sections")
            return
        }
        #expect(sections.flatMap(\.boxes).map(\.id) == ["b1"])
        #expect(sections[0].boxes[0].matchNote == "Matches: Gloves")
    }

    @Test("A box found by its own name does not explain itself twice")
    func nameMatchNeedsNoNote() async {
        let stub = StubInventory(
            allHouseholds: [household("h1", "Home")],
            allBoxes: [Box(id: "b1", name: "Winter", items: [BoxItem(id: "i1", name: "Winter hat")])]
        )
        let presenter = makePresenter(stub)
        await presenter.appeared()
        presenter.searchChanged("winter")

        guard case .sections(let sections) = presenter.viewState.content else {
            Issue.record("Expected sections")
            return
        }
        #expect(sections[0].boxes[0].matchNote == nil)
    }

    @Test("A search that matches nothing says what it was looking for")
    func noResults() async {
        let stub = StubInventory(
            allHouseholds: [household("h1", "Home")],
            allBoxes: [Box(id: "b1", name: "Winter")]
        )
        let presenter = makePresenter(stub)
        await presenter.appeared()
        presenter.searchChanged("zzz")

        #expect(presenter.viewState.content == .empty(message: InventoryCopy.noResults(for: "zzz")))
    }

    @Test("More than one household shows the switcher")
    func switcherAppears() async {
        let stub = StubInventory(allHouseholds: [household("h1", "Home"), household("h2", "Studio")])
        let presenter = makePresenter(stub)
        await presenter.appeared()

        #expect(presenter.viewState.isHouseholdSwitcherVisible)
        #expect(presenter.viewState.households.map(\.name) == ["Home", "Studio"])
    }

    @Test("Switching household clears the search and remembers the choice")
    func switchingHousehold() async {
        let defaults = emptyDefaults()
        let stub = StubInventory(
            allHouseholds: [household("h1", "Home"), household("h2", "Studio")],
            allBoxes: [Box(id: "b1", name: "Winter", householdID: "h1")]
        )
        let presenter = makePresenter(stub, defaults: defaults)
        await presenter.appeared()
        presenter.searchChanged("winter")

        await presenter.householdSelected("h2")

        #expect(presenter.viewState.activeHouseholdID == "h2")
        #expect(presenter.viewState.searchTerm.isEmpty)
        #expect(ActiveHouseholdStore(defaults: defaults).activeHouseholdID == "h2")
    }

    @Test("The household you were last in is the one that reopens")
    func reopensRemembered() async {
        let defaults = emptyDefaults()
        ActiveHouseholdStore(defaults: defaults).set("h2")

        let stub = StubInventory(allHouseholds: [household("h1", "Home"), household("h2", "Studio")])
        let presenter = makePresenter(stub, defaults: defaults)
        await presenter.appeared()

        #expect(presenter.viewState.title == "Studio")
    }

    @Test("Signing out forgets the household, so the next account starts clean")
    func signOutForgets() async {
        let defaults = emptyDefaults()
        let store = ActiveHouseholdStore(defaults: defaults)
        store.set("h1")

        final class Flag { var raised = false }
        let flag = Flag()
        let presenter = InventoryPresenter(
            userID: "user-1",
            repository: StubInventory(),
            activeHousehold: store,
            signOut: { flag.raised = true }
        )
        await presenter.signOutTapped()

        #expect(flag.raised)
        #expect(store.activeHouseholdID == nil)
    }
}

@Suite("Box detail presenter")
@MainActor
struct BoxDetailPresenterTests {

    @Test("Opens with the title the list already knew, not a blank bar")
    func borrowsTheTitle() {
        let presenter = BoxDetailPresenter(
            boxID: "b1",
            title: "Winter Clothes",
            householdID: "h1",
            userID: "user-1",
            reader: StubInventory(),
            nudges: StubNudges()
        )
        #expect(presenter.viewState.title == "Winter Clothes")
        #expect(presenter.viewState.content == .loading)
    }

    @Test("Quantities of one are left off, and taken items are marked")
    func itemPresentation() async {
        let stub = StubInventory(singleBox: Box(id: "b1", name: "Winter", location: "Attic", items: [
            BoxItem(id: "i1", name: "Scarf", quantity: 1, position: 0),
            BoxItem(id: "i2", name: "Gloves", quantity: 3, position: 1, isTaken: true),
        ]))
        let presenter = BoxDetailPresenter(
            boxID: "b1", title: "Winter", householdID: "h1", userID: "user-1",
            reader: stub, nudges: StubNudges()
        )
        await presenter.appeared()

        guard case .loaded(let box) = presenter.viewState.content else {
            Issue.record("Expected a loaded box")
            return
        }
        #expect(box.itemCount == "2 items")
        #expect(box.takenNote == "1 taken")
        #expect(box.location == "Attic")
        #expect(box.items.map(\.quantity) == [nil, "×3"])
        #expect(box.items.map(\.isTaken) == [false, true])
        #expect(box.emptyMessage == nil)
    }

    @Test("An empty box says so instead of showing an empty list")
    func emptyBox() async {
        let stub = StubInventory(singleBox: Box(id: "b1", name: "Spare"))
        let presenter = BoxDetailPresenter(
            boxID: "b1", title: "Spare", householdID: "h1", userID: "user-1",
            reader: stub, nudges: StubNudges()
        )
        await presenter.appeared()

        guard case .loaded(let box) = presenter.viewState.content else {
            Issue.record("Expected a loaded box")
            return
        }
        #expect(box.emptyMessage == InventoryCopy.emptyBox)
        #expect(box.items.isEmpty)
    }

    @Test("A box that is gone says that, not something went wrong")
    func missingBox() async {
        let presenter = BoxDetailPresenter(
            boxID: "b1",
            title: "Winter",
            householdID: "h1",
            userID: "user-1",
            reader: StubInventory(failure: .notFound),
            nudges: StubNudges()
        )
        await presenter.appeared()

        #expect(presenter.viewState.content
            == .failed(message: InventoryCopy.message(for: .notFound)))
    }

    // MARK: - Containers on the list
    //
    // Two rules, and they disagree on purpose. Browsing shows a room's top
    // level, because that is the only arrangement in which drawing a container
    // is worth anything. Filtering flattens, because a hit three containers
    // deep has to be reachable without opening all three.

    /// The household every test below shares: an attic holding a wardrobe and
    /// a box, with a second box inside the wardrobe.
    private func nestedStub() -> StubInventory {
        StubInventory(
            allHouseholds: [household("h1", "Home")],
            allRooms: [Room(id: "r1", name: "Attic", householdID: "h1")],
            allBoxes: [
                Box(id: "b1", name: "Winter", roomID: "r1", householdID: "h1"),
                Box(
                    id: "b2",
                    name: "Knitwear",
                    roomID: "r1",
                    householdID: "h1",
                    parentID: "c1"
                ),
                Box(
                    id: "c1",
                    name: "Wardrobe",
                    roomID: "r1",
                    householdID: "h1",
                    items: [BoxItem(id: "i1", name: "Coat", position: 0)],
                    type: "wardrobe"
                ),
            ]
        )
    }

    private func sections(
        _ presenter: InventoryPresenter
    ) -> [InventoryViewState.RoomSection]? {
        guard case .sections(let sections) = presenter.viewState.content else {
            Issue.record("Expected sections, got \(presenter.viewState.content)")
            return nil
        }
        return sections
    }

    @Test("Browsing lists a container and not what is inside it")
    func browsingShowsTopLevelOnly() async {
        let presenter = makePresenter(nestedStub())
        await presenter.appeared()

        guard let sections = sections(presenter) else { return }
        #expect(sections.count == 1)
        #expect(sections[0].containers.map(\.name) == ["Wardrobe"])
        // Knitwear is in the wardrobe, so the wardrobe row stands for it.
        #expect(sections[0].boxes.map(\.name) == ["Winter"])
    }

    /// At any depth, which is what someone scanning the list wants: a wardrobe
    /// holding a box of twelve things is not usefully "1 thing".
    @Test("A container row says how much it holds")
    func containerRowCountsItsContents() async {
        let presenter = makePresenter(nestedStub())
        await presenter.appeared()

        guard let sections = sections(presenter) else { return }
        #expect(sections[0].containers[0].contents == "1 box · 1 loose")
    }

    @Test("Searching reaches a box inside a container")
    func searchingFlattens() async {
        let presenter = makePresenter(nestedStub())
        await presenter.appeared()
        presenter.searchChanged("Knitwear")

        guard let sections = sections(presenter) else { return }
        #expect(sections.flatMap { $0.boxes.map(\.name) } == ["Knitwear"])
    }

    @Test("A container is a result in its own right")
    func containersAreSearchable() async {
        let presenter = makePresenter(nestedStub())
        await presenter.appeared()
        presenter.searchChanged("Wardrobe")

        guard let sections = sections(presenter) else { return }
        #expect(sections.flatMap { $0.containers.map(\.name) } == ["Wardrobe"])
        #expect(sections.allSatisfy { $0.boxes.isEmpty })
    }

    /// The hidden per-room holder for loose items is a place but never a row,
    /// so a household whose only real storage is a wardrobe must still list it
    /// rather than claim to be empty.
    @Test("A household with a container but no boxes is not empty")
    func containerOnlyHouseholdIsNotEmpty() async {
        let stub = StubInventory(
            allHouseholds: [household("h1", "Home")],
            allRooms: [Room(id: "r1", name: "Attic", householdID: "h1")],
            allBoxes: [
                Box(id: "c1", name: "Wardrobe", roomID: "r1", householdID: "h1", type: "wardrobe"),
            ]
        )
        let presenter = makePresenter(stub)
        await presenter.appeared()

        #expect(presenter.viewState.isSearchVisible)
        guard let sections = sections(presenter) else { return }
        #expect(sections[0].containers.map(\.name) == ["Wardrobe"])
    }

    @Test("A search matching nothing at all still says so")
    func nothingMatchesEvenWithContainers() async {
        let presenter = makePresenter(nestedStub())
        await presenter.appeared()
        presenter.searchChanged("piano")

        #expect(
            presenter.viewState.content
                == .empty(message: InventoryCopy.nothingMatches(term: "piano", tag: nil))
        )
    }
}
