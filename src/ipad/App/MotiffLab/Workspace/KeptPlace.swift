/// The view kept where it was while the notes are laid out again: changes made one after another each wait for the one before,
/// only the last of them is laid out, and the place they all come back to is that of before the first.
@MainActor
final class KeptPlace<Place> {
    private var last: Task<Void, Never>?
    /// Changes asked and not made yet.
    private var waiting = 0
    /// A change was made and is not laid out yet.
    private var changed = false
    private var place: Place?
    private var seen = false

    /// Makes `change`, which says whether it changed anything; when no other waits, lays the notes out (`engrave`) and shows
    /// the place that `see` gave.
    func keep(_ see: @escaping () async -> Place?, after change: @escaping () async -> Bool, engrave: @escaping () async -> Void,
              show: @escaping (Place) async -> Void) async {
        waiting += 1
        let before = last
        let mine = Task {
            await before?.value
            if !seen {
                place = await see()
                seen = true
            }
            if await change() { changed = true }
            waiting -= 1
            guard waiting == 0 else { return }
            if changed {
                changed = false
                await engrave()
                if let place { await show(place) }
            }
            // Another change asked meanwhile comes back to the same place.
            if waiting == 0 {
                place = nil
                seen = false
            }
        }
        last = mine
        await mine.value
    }
}
