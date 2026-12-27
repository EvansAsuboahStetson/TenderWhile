import SwiftUI

struct FamilyHelp: View {
  let room: FamilyRoom?
  let shelf: FamilyShelf
  let hasDraft: Bool
  let invited: Bool
  @Environment(\.dismiss) private var dismiss
  @State private var watching = false

  var body: some View {
    NavigationStack {
      List {
        Section {
          Button {
            watching = true
          } label: {
            Label("Watch the family tour", systemImage: "play.circle").frame(minHeight: 44)
          }
        }
        if let room {
          Section("In this room") {
            Text(
              room.owned && room.share == nil
                ? "This room is private to your iCloud account. Inviting someone gives them access to earlier and future memories here."
                : "Everyone who joins can see earlier and future memories in this room and save copies."
            )
            if room.writable {
              Text(
                "Choose “" + (hasDraft ? "Continue your memory" : shelf.contribution)
                  + "” under the picture. Check who can see it before saving.")
            } else {
              Text("You can look and listen here. Ask the owner for editing access to contribute.")
            }
          }
          Section("Show me around") {
            ForEach(FamilyShelf.destinations, id: \.self) { item in
              DisclosureGroup {
                Text(explanation(item))
              } label: {
                Label(item.rawValue + " · " + item.contents, systemImage: item.icon)
              }
            }
            topic(
              "Candle and envelope",
              "The candle is shared. Editors can tap it to light it or put it out for everyone. An envelope opens a memory you haven’t seen yet."
            )
            topic(
              "Find an older memory",
              "Open Bookshelf and choose Filter to narrow by person or year. Choose All people and years to reset. Favourites stay on this device."
            )
          }
        } else {
          Section("Getting started") {
            if invited {
              Text(
                "Your invitation is waiting. Choose Accept invitation to join or Dismiss to set it aside."
              )
            }
            topic(
              "Create a private room",
              "Enter a name under New room name. Choose Create private room. You can add memories before inviting anyone."
            )
            topic(
              "Join a room",
              "Open the iCloud invitation you received. In the Tenderwhile menu, choose Review family invitation, then Accept invitation. Sign in to iCloud if asked."
            )
            topic(
              "Find a room",
              "Choose a name under Your rooms. If a room is missing, tap Refresh and check that you’re signed in to the invited iCloud account."
            )
          }
        }
        Section("Sharing and privacy") {
          if room?.owned != false {
            topic(
              "Invite family",
              "Inside your room, choose Invite family, then Choose people. Give people view or edit access. They can see everything already in this room and anything you add later. Use Manage sharing to review access."
            )
          }
          topic(
            "What stays private?",
            "Your personal places stay separate. Only memories added to this iCloud room are in it. Personal backups and Recently Deleted cannot recover deleted family memories."
          )
          topic(
            "Is this a call?",
            "Family members can visit at different times. For a live SharePlay visit, choose Telephone in the Tenderwhile menu."
          )
        }
      }
      .navigationTitle("Family help").navigationBarTitleDisplayMode(.inline)
      .toolbar { Button("Done") { dismiss() }.accessibilityIdentifier("familyHelp.done") }
      .fullScreenCover(isPresented: $watching) { RoomTour(family: true) }
    }
  }

  private func topic(_ title: String, _ detail: String) -> some View {
    DisclosureGroup(title) { Text(detail) }
  }

  private func explanation(_ item: FamilyShelf) -> String {
    let action = room?.writable == true ? " Choose “" + item.contribution + "” to contribute." : ""
    switch item {
    case .photo: return "Open a photograph, then swipe to browse." + action
    case .note: return "Read written memories from this room." + action
    case .audio: return "Listen to recordings. Audio files can be up to 50 MB." + action
    case .video:
      return
        "Play films up to 50 MB. In shared rooms, editors can start Watch Together and viewers can join. Voice chat is separate."
        + action
    default: return "Browse every kind of memory in this room. Choose a volume to go further back."
    }
  }
}
