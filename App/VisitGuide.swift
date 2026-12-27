import SwiftUI

struct EntranceActions: View {
  let chair: Chair
  let light: Light
  let personal: Bool
  let sit, outside, leave, remember: () -> Void
  @Environment(\.dynamicTypeSize) private var type
  @Environment(\.colorSchemeContrast) private var contrast

  var body: some View {
    VStack(spacing: 10) {
      HStack(spacing: 0) {
        Button(action: sit) {
          Label(
            personal || chair.name.isEmpty ? "Just sit" : chair.invitation,
            systemImage: "chair.lounge"
          )
          .font(.headline).multilineTextAlignment(.center)
          .frame(maxWidth: .infinity, minHeight: 50).padding(.horizontal, 12)
          .contentShape(Rectangle())
        }.accessibilityHint("Go straight to the chair.").guideSpot(.sit)
        Rectangle().frame(width: 1, height: 24).opacity(0.4).accessibilityHidden(true)
        Button(action: outside) {
          Image(systemName: "sun.horizon").frame(width: 58, height: 50).contentShape(Rectangle())
        }.accessibilityLabel("Sit outside")
          .accessibilityHint("Visit the outdoor seat.").guideSpot(.outside)
      }
      .foregroundStyle(light.wall).tint(light.wall)
      .background(light.ink, in: RoundedRectangle(cornerRadius: 26))
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 10) { secondary }.fixedSize(horizontal: true, vertical: false)
        VStack(spacing: 8) { secondary }
      }
    }
    .padding(.horizontal, type.isAccessibilitySize ? 16 : 26)
    .buttonStyle(.plain)
  }

  @ViewBuilder private var secondary: some View {
    action("Leave something", "square.and.pencil", leave).guideSpot(.leave)
      .accessibilityHint("Write a letter, add photos or record a voice note.")
    action("Remember", "book.closed", remember).guideSpot(.remember)
      .accessibilityHint("Browse memories in this place, newest first.")
  }

  private func action(_ title: String, _ icon: String, _ perform: @escaping () -> Void) -> some View
  {
    Button(action: perform) {
      Label(title, systemImage: icon).font(.subheadline.weight(.medium))
        .multilineTextAlignment(.center).padding(.horizontal, 14).padding(.vertical, 6)
        .frame(minHeight: 48)
        .background(
          light.wall.opacity(contrast == .increased ? 1 : 0.72),
          in: RoundedRectangle(cornerRadius: 24)
        )
        .overlay(
          RoundedRectangle(cornerRadius: 24).stroke(
            light.ink, lineWidth: contrast == .increased ? 2 : 1)
        )
        .contentShape(Rectangle())
    }
  }
}

struct ShareInstructions: View {
  @Environment(PrivacySession.self) private var session
  var body: some View {
    let policy = session.gate.policy
    DisclosureGroup {
      VStack(alignment: .leading, spacing: 10) {
        if policy.locked {
          Text("App lock pauses sharing from other apps. You can still add photos here.")
        } else if policy.sharing == .off {
          Text(
            "Sharing is off. To turn it on, open Tenderwhile, choose Privacy, then Show in share sheet."
          )
        } else {
          Text(
            "In Photos or another app, select one photo or a little text. Tap Share, then TenderWhile. Look under More if it’s missing."
          )
          Text("Choose a place. To add a note or recording, select Finish in TenderWhile first.")
          if policy.sharing == .numbered {
            Text("Privacy is hiding names. Place numbers can change when places change.")
          }
          Text(
            "Return to that place and open Remember to find the envelope. Nothing is sent to another person."
          )
        }
      }.font(.body).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
    } label: {
      Label("Share from another app", systemImage: "square.and.arrow.up")
        .frame(minHeight: 48)
    }
  }
}

struct VisitHelp: View {
  @State private var watching = false
  #if FAMILY_CONNECTIONS
    @State private var familyTour = false
  #endif
  let showGuide: () -> Void
  var body: some View {
    List {
      Section {
        Button(action: showGuide) {
          Label("Show me around", systemImage: "hand.tap").frame(minHeight: 48)
        }.accessibilityHint("Explore the controls here without changing anything.")
        Button {
          watching = true
        } label: {
          Label("Watch a little tour", systemImage: "play.circle").frame(minHeight: 48)
        }.accessibilityHint("One minute and sixteen seconds with captions and chapter choices.")
          .fullScreenCover(isPresented: $watching) { RoomTour() }
      }
      Section("Start here") {
        topic(
          "Sit with them",
          "Choose the chair to sit down or the sun to sit outside. From the indoor chair, choose Quiet mode. Tap anywhere to show choices. Use the speaker for weather sound or choose Change scene. Exit quiet mode returns you to the same seat."
        )
        topic(
          "Leave something",
          "Write a letter, add up to four photos or record a voice note. Choose Save memory to find a stone note in Remember. Save draft keeps it with the stone for later."
        )
        topic(
          "Remember",
          "Find letters, prints, stone entries and envelopes by date. Open a print and choose Turn over to read or write on the back."
        )
        ShareInstructions()
      }
      Section("Your room") {
        topic(
          "Their Things",
          "Open Their Things from the Tenderwhile menu. Choose a photo or a keepsake, pick a spot and add a story. Tap Place to save. Sit in the indoor chair and tap the belonging to revisit it. Removed belongings go to Recently Deleted."
        )
        topic(
          "Places and chairs",
          "Choose Switch places in the Tenderwhile menu to create a place or open Just me. Touch and hold the second chair to edit its name or photo. Tap the clock to remember a date."
        )
        topic(
          "The stone",
          "Tap the walnut tray. Tap the stone to pick it up, then flick it across the tray. Throw away moves saved entries and the draft to Recently Deleted."
        )
        topic(
          "Light and motion",
          "Tap the window for weather and light. Slide on the lamp to dim it. Room settings lets you turn off Look around. Pause stills the view."
        )
        topic(
          "Music and sound",
          "While seated, tap the music note for Our Songs. Outside, tap the record to play or pause. Room settings includes footsteps and stone sounds."
        )
      }
      #if FAMILY_CONNECTIONS
        Section("Family") {
          Button {
            familyTour = true
          } label: {
            Label("Watch the family tour", systemImage: "play.circle").frame(minHeight: 44)
          }.fullScreenCover(isPresented: $familyTour) { RoomTour(family: true) }
          topic(
            "Family rooms",
            "Choose Family rooms in the Tenderwhile menu. Only memories you add there go to iCloud. Everyone who joins a shared room can see earlier and future memories."
          )
          topic(
            "Sit Together",
            "Choose Telephone to share the view and candle during a SharePlay call. Your memories stay private."
          )
        }
      #endif
      Section("Privacy and recovery") {
        topic(
          "Protect your memories",
          "Open Privacy to set up app lock or hide place names when sharing. Backup & Restore saves an encrypted copy to Files. Keep your password safe."
        )
        topic(
          "Find a deleted item",
          "Choose Recently Deleted & Places. Restore a removed place before looking for its earlier deletions. Backups exclude deleted items."
        )
      }
      Text(
        "This room has no live support. If you are in immediate danger, contact local emergency services."
      )
      .font(.footnote)
    }
  }
  private func topic(_ title: String, _ detail: String) -> some View {
    DisclosureGroup {
      Text(detail).padding(.vertical, 8)
    } label: {
      Text(title).frame(minHeight: 44)
    }
  }
}

struct RememberList: View {
  let rows: [MemoryRow]
  @Binding var filter: MemoryFilter
  let add: () -> Void
  let open: (MemoryRow) -> Void
  @Environment(\.dynamicTypeSize) private var type

  var body: some View {
    let months = filter.months(in: rows)
    LazyVStack(alignment: .leading, spacing: 12) {
      if rows.isEmpty {
        Text("Your memories will be here.").font(.system(.title2, design: .serif))
        Text("Letters, photos, voice notes and envelopes you save here stay on this device.")
        Button("Leave a first memory", action: add).frame(minHeight: 48).buttonStyle(.bordered)
        ShareInstructions()
      } else {
        Picker("Show", selection: $filter) {
          ForEach(MemoryFilter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }.pickerStyle(.menu).frame(minHeight: 44).accessibilityHint("Filter by type of memory.")
        if months.isEmpty {
          Text("No matches in this place.")
          Button("Show all memories") { filter = .all }.frame(minHeight: 44)
        }
        ForEach(months) { month in
          Text(month.id, format: .dateTime.month(.wide).year())
            .font(.headline).padding(.top, 4).accessibilityAddTraits(.isHeader)
          ForEach(month.rows) { row in
            Button {
              open(row)
            } label: {
              HStack(spacing: 14) {
                if !type.isAccessibilitySize {
                  Image(systemName: symbol(row.kind)).font(.title2).frame(width: 32)
                    .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 5) {
                  Text(row.title).font(.system(.headline, design: .serif))
                  Text(row.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.subheadline).foregroundStyle(.white.opacity(0.85))
                }
                Spacer()
                Image(systemName: "chevron.right").accessibilityHidden(true)
              }.padding(14).frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                .background(.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 14))
                .contentShape(Rectangle())
            }.multilineTextAlignment(.leading).buttonStyle(.plain)
              .accessibilityElement(children: .combine).accessibilityHint("Open memory")
              .accessibilityIdentifier("remember.item")
          }
        }
      }
    }.padding(22).foregroundStyle(.white)
  }
  private func symbol(_ kind: MemoryRow.Kind) -> String {
    switch kind {
    case .letter: "pencil.line"
    case .photos: "photo.stack"
    case .stone: "circle"
    case .recording, .chairVoice: "waveform"
    case .envelope: "envelope"
    }
  }
}
