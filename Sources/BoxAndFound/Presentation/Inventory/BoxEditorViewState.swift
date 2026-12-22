import Foundation

/// Everything the box editor draws.
struct BoxEditorViewState: Equatable {

    /// One tag, ready to draw. Keyed by its lowercased form because that is
    /// how tags are de-duplicated — two chips differing only in case are one
    /// tag, and SwiftUI would otherwise be handed a duplicate id.
    struct TagChip: Equatable, Identifiable {
        let label: String
        var id: String { label.lowercased() }
    }

    struct ItemRow: Equatable, Identifiable {
        /// Local to the editor and stable for as long as the row is on screen.
        /// A new item has no database id until it is saved, and SwiftUI still
        /// needs something to identify it by.
        let id: String
        let name: String
        let quantity: Int
        /// "×3", or nil for a single one.
        let quantityLabel: String?
        let isTaken: Bool
        let tags: [TagChip]
        /// What is half-typed in this row's tag field. Per row, so typing into
        /// one item's tags does not fill in every other item's.
        let tagDraft: String
        /// False once the item is carrying as many tags as it may. The field
        /// goes away rather than taking a tag it would then drop — a control
        /// that accepts input and discards it is worse than one that is not
        /// there. Android's `TagEditor` settled this.
        let isTagFieldVisible: Bool
    }

    struct IconOption: Equatable, Identifiable {
        let key: String
        let symbol: String
        let isSelected: Bool
        var id: String { key }
    }

    struct RoomOption: Equatable, Identifiable {
        /// Empty for "No room" — `boxes.room_id` is nullable.
        let id: String
        let name: String
        let isSelected: Bool
    }

    struct Notice: Equatable {
        enum Kind: Equatable { case error, success }
        let kind: Kind
        let text: String
    }

    enum Photo: Equatable {
        case none
        /// Already on the box. Nil URL means it could not be signed.
        case existing(URL?)
        /// Chosen in this session and not uploaded yet.
        case picked
    }

    var title: String
    var isLoading: Bool

    var name: String
    var location: String
    var icons: [IconOption]
    var rooms: [RoomOption]
    var items: [ItemRow]
    var newItemName: String
    var photo: Photo

    /// The box's own tags. Items carry their own, on the rows.
    var tags: [TagChip]
    var tagDraft: String
    /// False at the cap, for the same reason as `ItemRow.isTagFieldVisible`.
    var isTagFieldVisible: Bool
    /// Said in the field's place once it has gone, so the cap is explained
    /// rather than just enforced.
    var tagLimitNote: String?

    var saveTitle: String
    var isSaveEnabled: Bool
    var isSaving: Bool
    var isDeleteVisible: Bool
    var notice: Notice?

    /// Flips once the write has landed, so the view can pop. The presenter
    /// decides when the screen is done, not the button that started it.
    var isFinished: Bool
}
