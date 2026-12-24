import SwiftUI

struct MemoryManagement: View {
  let places: Places
  private enum Action {
    case remove(Destination)
    case restore(DeletedItem)
    case purge(DeletedItem)
    var title: String {
      switch self {
      case .remove(let place):
        let fixed = place.id == PlaceBook.personal || place.id == PlaceBook.lake
        return fixed ? "Reset \(place.label)?" : "Remove \(place.label)?"
      case .restore: return "Restore this item?"
      case .purge: return "Delete permanently?"
      }
    }
    var message: String {
      switch self {
      case .remove(let place):
        let fixed = place.id == PlaceBook.personal || place.id == PlaceBook.lake
        return
          "All memories, records, envelopes, settings and earlier deletions move to Recently Deleted. The reminder will be canceled."
          + (fixed ? " This built-in place will stay empty." : "")
      case .restore:
        return "Newer memories won’t be replaced. Set up any reminders again after restoring."
      case .purge:
        return
          "This also erases anything inside the item. You can’t undo this. Copies in exported backups are unaffected."
      }
    }
  }
  @State private var destinations: [Destination] = []
  @State private var items: [DeletedItem] = []
  @State private var pending: Action?
  @State private var busy = false
  @State private var notice: String?
  @State private var confirming = false

  var body: some View {
    NavigationStack {
      List {
        if let notice { Section { Text(notice) } }
        Section {
          if items.isEmpty { Text("No deleted items").foregroundStyle(.secondary) }
          ForEach(items) { item in
            VStack(alignment: .leading, spacing: 8) {
              Text(item.isPlace ? "Place · " + item.info.label : item.info.label).font(.headline)
              if !item.isPlace, let owner = destinations.first(where: { $0.id == item.owner }) {
                Text(owner.label)
              }
              Text(item.info.date.formatted(date: .abbreviated, time: .standard))
                .font(.footnote).foregroundStyle(.secondary)
              HStack {
                Button("Restore") { ask(.restore(item)) }.frame(minHeight: 44)
                Spacer()
                Button("Delete permanently", role: .destructive) { ask(.purge(item)) }
                  .frame(minHeight: 44)
              }.buttonStyle(.borderless)
            }.privacySensitive()
          }
        } header: {
          Text("Recently Deleted")
        } footer: {
          Text(
            "Kept on this device until restored or permanently deleted. Backups exclude these items. Restoring a backup clears this list."
          )
        }
        Section("Manage places") {
          ForEach(destinations) { place in
            let fixed = place.id == PlaceBook.lake || place.id == PlaceBook.personal
            Button(role: .destructive) {
              ask(.remove(place))
            } label: {
              Text((fixed ? "Reset " : "Remove ") + place.label)
                .frame(minHeight: 44).privacySensitive()
            }
          }
        }
      }
      .navigationTitle("Your memories")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done") {
            places.managingMemories = false
            places.load()
          }
        }
      }
      .disabled(busy)
      .overlay {
        if busy {
          ProgressView("Updating places…").padding().background(
            .regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        }
      }
      .alert(pending?.title ?? "", isPresented: $confirming, presenting: pending) { action in
        Button("Cancel", role: .cancel) {}
        switch action {
        case .remove: Button("Move to Recently Deleted", role: .destructive) { run(action) }
        case .restore: Button("Restore item") { run(action) }
        case .purge: Button("Delete forever", role: .destructive) { run(action) }
        }
      } message: { action in
        Text(action.message)
      }
      .onAppear { refresh() }
    }
  }

  private func ask(_ action: Action) {
    pending = action
    confirming = true
  }

  private func refresh() {
    do {
      let root = places.root
      destinations = try root.destinations()
      if !destinations.contains(where: { $0.id == PlaceBook.personal }) {
        destinations.append(Destination(id: PlaceBook.personal, label: "Just me"))
      }
      items = try root.deletedItems()
    } catch {
      destinations = []
      items = []
      notice = "Couldn’t read the list. Close this screen and try again."
    }
  }

  private func run(_ action: Action) {
    guard !busy else { return }
    busy = true
    notice = nil
    let root = places.root
    Task {
      let result = await Task.detached(priority: .userInitiated) {
        switch action {
        case .remove(let place):
          try root.pauseAndCollectShares()
          try root.removePlace(place.id)
        case .restore(let item): try root.recover(item)
        case .purge(let item): try root.purge(item)
        }
      }.result
      switch result {
      case .success:
        if case .remove(let place) = action { DayReminder(place: place.id).cancel() }
      case .failure:
        notice =
          "Couldn’t make that change. Check free space and existing items. Restore a missing print before its writing, or reset a changed built-in place before restoring its earlier contents."
      }
      do { try root.syncShares(collect: false) } catch {
        notice = "Sharing needs a refresh. Reopen TenderWhile."
      }
      refresh()
      busy = false
    }
  }
}
