import Foundation

/// A patch for a box: only the fields the editor changed.
///
/// Sending the whole row instead would overwrite whatever another member
/// edited in the meantime — the same class of bug the item diff exists to
/// avoid, one table up.
struct BoxChanges: Equatable, Sendable {
    var name: FieldChange<String> = .unchanged
    var icon: FieldChange<String> = .unchanged
    var location: FieldChange<String> = .unchanged
    var roomID: FieldChange<String> = .unchanged
    var imageURL: FieldChange<String> = .unchanged
    /// Already through `Tags.normalise` by the time it gets here, because the
    /// column is shared with two other clients and a tag typed on a phone has
    /// to come out identical to the same tag typed in a browser.
    ///
    /// `.set(nil)` and `.set([])` both mean "no tags": the column is
    /// `text[] not null default '{}'`, so there is nothing a null could land
    /// in. The write side folds the two together rather than being refused.
    var tags: FieldChange<[String]> = .unchanged

    var isEmpty: Bool {
        name == .unchanged
            && icon == .unchanged
            && location == .unchanged
            && roomID == .unchanged
            && imageURL == .unchanged
            && tags == .unchanged
    }
}
