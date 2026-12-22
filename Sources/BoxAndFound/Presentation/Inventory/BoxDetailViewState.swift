import Foundation

/// Everything the box detail screen draws.
struct BoxDetailViewState: Equatable {

    struct ItemRow: Equatable, Identifiable {
        let id: String
        let name: String
        /// "×3", or nil for a single one — "×1" on every row is noise.
        let quantity: String?
        let isTaken: Bool
        /// A write is in flight for this row, so a second tap is refused and
        /// the row can say why it looks unresponsive.
        let isBusy: Bool
        /// Offered only for an item someone else took. Asking yourself for
        /// something back is not a feature.
        let canAskBack: Bool
        /// This item's tags on one line — "winter · fragile" — or nil when it
        /// has none. Already worded, because `InventoryCopy` owns the
        /// separator and a view should not be choosing punctuation.
        let tagLine: String?
        /// False while anything on this row is being written, and for an item
        /// that is out: moving something someone is holding would change where
        /// it belongs under them.
        let canMove: Bool
    }

    /// Adding something to a box without opening the editor.
    ///
    /// On the screen rather than behind a button: putting a thing in a box is
    /// the most frequent thing anyone does to one, and it used to mean opening
    /// the whole editor, scrolling to the item section and saving.
    struct QuickAdd: Equatable {
        let name: String
        let quantity: Int
        let quantityLabel: String
        let isAddEnabled: Bool
        let isAdding: Bool
    }

    /// One tag on the item sheet.
    ///
    /// Its own type rather than the editor's: each screen owns its UI models,
    /// and a chip here is tapped to remove where the editor's does the same on
    /// a different screen. Sharing one would couple the two.
    struct TagChip: Equatable, Identifiable {
        let label: String
        var id: String { label.lowercased() }
    }

    /// Editing one item without opening the whole box editor.
    ///
    /// A name typed wrong, a count that turns out to be six rather than four,
    /// a tag worth putting on one thing: all of it used to mean opening the
    /// editor, or deleting the item and typing it again.
    struct ItemSheet: Equatable {
        let itemID: String
        let name: String
        let quantity: Int
        let quantityLabel: String
        let tags: [TagChip]
        let tagDraft: String
        /// False at the cap, as everywhere else tags are typed.
        let isTagFieldVisible: Bool
        let tagLimitNote: String?
        /// A blank name is not a rename: the sheet refuses it rather than
        /// writing an item with no name at all.
        let isSaveEnabled: Bool
        let isSaving: Bool
    }

    /// Choosing where an item goes, once "move" has been tapped on a row.
    struct MoveSheet: Equatable {
        let itemName: String
        let targets: [Target]
        let isLoadingTargets: Bool
        let isMoving: Bool
        /// Said in the list's place when this is the household's only box:
        /// there is nowhere to move anything to, which is worth saying rather
        /// than showing an empty list.
        let emptyMessage: String?

        struct Target: Equatable, Identifiable {
            let id: String
            let name: String
            let symbol: String
            let detail: String?
        }
    }

    /// The sheet for asking an item back.
    struct NudgeSheet: Equatable {
        let itemID: String
        let title: String
        let message: String
        /// "You asked recently. You can ask again in about 3 hours." Nil when
        /// the window is clear.
        let cooldownNote: String?
        let canSend: Bool
        let isSending: Bool
    }

    struct Loaded: Equatable {
        let symbol: String
        let location: String?
        let imageURL: URL?
        let itemCount: String
        let takenNote: String?
        /// The box's own tags, read-only here — editing them is the editor's
        /// job. The derived "taken" tag is deliberately not among them: the
        /// line above already says how many are out, and a chip repeating it
        /// would read as a tag someone chose.
        let tags: [String]
        let items: [ItemRow]
        /// Shown in place of the list when the box has nothing in it.
        let emptyMessage: String?
        /// Requests pointed at this person for items in this box, already
        /// worded — "Cosmin asked for the Scarf back".
        let pendingNotes: [String]
        /// Below the list, where the next thing to go in the box is typed.
        let quickAdd: QuickAdd
    }

    enum Content: Equatable {
        case loading
        case failed(message: String)
        case loaded(Loaded)
    }

    var title: String
    /// Nothing to edit until the box has actually arrived.
    var isEditVisible: Bool
    var content: Content
    var nudgeSheet: NudgeSheet?
    var moveSheet: MoveSheet?
    var itemSheet: ItemSheet?
    /// Said once, after a request goes out.
    var notice: String?
}
