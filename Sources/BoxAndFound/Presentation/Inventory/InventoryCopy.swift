import Foundation

/// Where the inventory becomes words. The counterpart of `AuthCopy`, and for
/// the same reason: no repository carries a sentence, and no view sees a
/// `InventoryFailure`.
enum InventoryCopy {

    static let unassignedRoom = "No room"
    static let noHouseholds = "You are not in a household yet. Create one on the web to get started."
    static let noBoxes = "No boxes in this household yet."
    static let emptyBox = "Nothing in this box yet."

    /// Said where the tag field used to be, once the cap is reached.
    ///
    /// The number comes from `Tags.maxCount` rather than the sentence, so the
    /// copy cannot drift from the rule all three clients share.
    static let tagLimitNote = "\(Tags.maxCount) tags is the limit. Remove one to add another."

    /// What the tag field offers, and the comma that separates two of them.
    static let tagFieldPrompt = "e.g. fragile, winter"

    /// The same field on an item row, where there is less width and the row
    /// already says what it is about.
    static let itemTagFieldPrompt = "Tag this item"

    /// An item's tags on a screen that only reads them.
    ///
    /// Joined into one line rather than drawn as chips: these sit inside a row
    /// that is itself a button, and a wrapping layout nested in a button in a
    /// stack is exactly the arrangement that cost this project two blank tag
    /// bars. A line of muted text cannot fail to draw.
    static func tagLine(_ tags: [String]) -> String? {
        let list = Tags.normalise(tags)
        return list.isEmpty ? nil : list.joined(separator: " \u{00B7} ")
    }

    // MARK: - Quick add and moving

    static let quickAddPrompt = "Add something to this box"
    static let quickAddButton = "Add to box"
    static let moveTitle = "Move to another box"

    /// Said in the target list's place when this household has one box.
    static let noMoveTargets = "This is the only box in this household."

    /// What a move target row says under its name: where the box is, and how
    /// much is already in it.
    static func moveTargetDetail(location: String?, itemCount: Int) -> String? {
        let count = itemCount == 1 ? "1 item" : "\(itemCount) items"
        guard let location = location?.trimmed.nilIfEmpty else { return count }
        return "\(location) \u{00B7} \(count)"
    }

    static func movedNote(item: String, toBox: String) -> String {
        "Moved \(item) to \(toBox)."
    }

    static func noResults(for term: String) -> String {
        "Nothing matches \u{201C}\(term)\u{201D}."
    }

    /// Why the list is empty, naming whichever of the two narrowed it — or
    /// both, since a tag narrows a search rather than replacing it. Naming
    /// only one leaves someone clearing a filter that was not the reason.
    static func nothingMatches(term: String, tag: String?) -> String {
        guard let tag else { return noResults(for: term) }
        return term.isEmpty
            ? "Nothing is tagged \u{201C}\(tag)\u{201D}."
            : "Nothing tagged \u{201C}\(tag)\u{201D} matches \u{201C}\(term)\u{201D}."
    }

    static func message(for failure: InventoryFailure) -> String {
        switch failure {
        case .network:
            "No connection. Check your network and try again."
        case .notFound:
            "That box is no longer here."
        case .unknown:
            "Something went wrong. Try again."
        }
    }

    /// "4 items", "1 item", "Empty". Pluralised here so no view has to.
    static func itemCount(_ count: Int) -> String {
        switch count {
        case 0: "Empty"
        case 1: "1 item"
        default: "\(count) items"
        }
    }

    /// Nil when nothing is out — an absent line reads better than "0 taken".
    static func takenNote(_ count: Int) -> String? {
        count == 0 ? nil : "\(count) taken"
    }

    /// Why a box is in the results, when its own name does not say so.
    ///
    /// Only the first few are named: a box with thirty matching items would
    /// otherwise push every other result off the screen.
    static func matchNote(itemNames: [String], limit: Int = 3) -> String? {
        let named = itemNames.filter { !$0.isEmpty }
        guard !named.isEmpty else { return nil }
        let shown = named.prefix(limit).joined(separator: ", ")
        let remainder = named.count - min(limit, named.count)
        return remainder > 0 ? "Matches: \(shown) +\(remainder) more" : "Matches: \(shown)"
    }

    /// A box with no name still needs something to tap.
    static func boxName(_ name: String?) -> String {
        guard let name, !name.trimmingCharacters(in: .whitespaces).isEmpty else {
            return "Untitled box"
        }
        return name
    }

    /// An item with no name still needs a row.
    static func itemName(_ name: String?) -> String {
        guard let name, !name.trimmingCharacters(in: .whitespaces).isEmpty else {
            return "Untitled item"
        }
        return name
    }

    static func householdName(_ name: String?) -> String {
        guard let name, !name.trimmingCharacters(in: .whitespaces).isEmpty else {
            return "Household"
        }
        return name
    }

    static func roomName(_ name: String?) -> String {
        guard let name, !name.trimmingCharacters(in: .whitespaces).isEmpty else {
            return unassignedRoom
        }
        return name
    }
}
