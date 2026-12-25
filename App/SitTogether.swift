@preconcurrency import GroupActivities
import SwiftUI
import UIKit

struct SitTogether: GroupActivity {
  static let activityIdentifier = "com.evansasuboah.tenderwhile.dev.sit"
  var seat = SharedSeat()
  var metadata: GroupActivityMetadata {
    var value = GroupActivityMetadata()
    value.title = "Sit Together"
    value.subtitle = "Share the view and a candle in TenderWhile"
    value.type = .generic
    value.supportsContinuationOnTV = false
    return value
  }
}

@MainActor @Observable final class FamilyCall {
  var incoming: GroupSession<SitTogether>?
  var joined = false
  var seat = SharedSeat()
  var count = 0
  private var session: GroupSession<SitTogether>?
  private var observers: [Task<Void, Never>] = []

  func listen() async {
    #if FAMILY_CONNECTIONS
      for await offer in SitTogether.sessions() {
        guard !Task.isCancelled else { return }
        if session?.id == offer.id || incoming?.id == offer.id { continue }
        leave()
        incoming = offer
        observers.append(
          Task { [weak self] in
            for await state in offer.$state.values {
              guard !Task.isCancelled, let self else { return }
              switch state {
              case .invalidated:
                self.clear()
                return
              case .joined: self.joined = true
              default: break
              }
            }
          })
      }
    #endif
  }
  func join() {
    guard let offer = incoming else { return }
    session = offer
    incoming = nil
    seat = offer.activity.seat
    observers.append(
      Task { [weak self] in
        for await activity in offer.$activity.values {
          guard !Task.isCancelled else { return }
          self?.seat = activity.seat
        }
      })
    observers.append(
      Task { [weak self] in
        for await people in offer.$activeParticipants.values {
          guard !Task.isCancelled else { return }
          self?.count = people.count
        }
      })
    offer.join()
  }
  func update(_ choice: SharedSeat) {
    seat = choice
    if joined { session?.activity = SitTogether(seat: choice) }
  }
  func leave() {
    (session ?? incoming)?.leave()
    clear()
  }
  private func clear() {
    for observer in observers { observer.cancel() }
    observers.removeAll()
    incoming = nil
    session = nil
    joined = false
    count = 0
    seat = SharedSeat()
  }
  var connecting: Bool { session != nil && !joined }
}

private struct FaceTimeInvite: UIViewControllerRepresentable {
  let controller: GroupActivitySharingController
  func makeUIViewController(context: Context) -> GroupActivitySharingController { controller }
  func updateUIViewController(_ controller: GroupActivitySharingController, context: Context) {}
}

struct TelephonePanel: View {
  let call: FamilyCall
  @Environment(\.dismiss) private var dismiss
  @State private var controller: GroupActivitySharingController?
  @State private var presenting = false
  @State private var preview = false
  @State private var failure = false
  private var active: Bool { call.joined || call.connecting }
  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 20) {
          if active || preview {
            sharedView
          } else {
            RotaryPhone().frame(width: 168, height: 114).padding(.top, 6)
            Text("A Familiar Voice").font(.system(.title2, design: .serif))
            Text(
              "Choose someone to sit with. Only the view and candle are shared during SharePlay. Your own room stays private."
            )
            .multilineTextAlignment(.center).foregroundStyle(.secondary)
            if call.incoming != nil {
              Button("Join Sit Together") { call.join() }.buttonStyle(.borderedProminent)
              Button("Not right now") { call.leave() }
            } else {
              #if FAMILY_CONNECTIONS
                Button("Invite with SharePlay", systemImage: "shareplay") {
                  do {
                    controller = try GroupActivitySharingController(SitTogether())
                    presenting = true
                  } catch { failure = true }
                }.buttonStyle(.borderedProminent)
              #else
                Text(
                  "This build supports a local preview. Live invitations and family rooms need iCloud and SharePlay enabled for TenderWhile."
                ).font(.footnote)
              #endif
              Button("Preview sitting together") { preview = true }
            }
            Divider()
            #if FAMILY_CONNECTIONS
              NavigationLink {
                FamilyRooms()
              } label: {
                Label(
                  Invitations.shared.pending == nil ? "Family rooms" : "Review family invitation",
                  systemImage: "person.2")
              }
              Text("Family rooms use iCloud. Add only the memories you want to keep there.").font(
                .footnote)
            #endif
          }
        }.padding(24)
      }
      .navigationTitle(active ? "Sit Together" : "Telephone").navigationBarTitleDisplayMode(.inline)
      .toolbar { if !active { Button("Done") { dismiss() } } }
      .interactiveDismissDisabled(active)
      .sheet(isPresented: $presenting, onDismiss: { controller = nil }) {
        if let controller { FaceTimeInvite(controller: controller) }
      }
      .onChange(of: call.incoming?.id) { _, id in
        if id != nil {
          presenting = false
          preview = false
        }
      }
      .alert("SharePlay isn’t available right now.", isPresented: $failure) { Button("OK") {} }
    }
  }
  private var sharedView: some View {
    VStack(spacing: 18) {
      Text(
        preview
          ? "Private preview" : call.connecting ? "Connecting…" : "\(call.count) in this session"
      )
      .font(.headline)
      if let landscape = UIImage(named: call.seat.view.outdoorAsset) {
        Image(uiImage: landscape).resizable().scaledToFit()
          .overlay {
            GeometryReader { proxy in
              let w = proxy.size.width
              let level: CGFloat =
                call.seat.view == .lake ? 0.686 : call.seat.view == .city ? 0.699 : 0.694
              OutdoorCandle(lit: call.seat.candle, moving: false)
                .frame(width: w * 0.095, height: w * 0.124)
                .position(x: w * 0.77, y: proxy.size.height * level - w * 0.062)
            }
          }.clipShape(RoundedRectangle(cornerRadius: 24)).accessibilityHidden(true)
          .frame(maxHeight: 435)
      }
      Picker(
        "Shared view",
        selection: Binding(
          get: { call.seat.view },
          set: { call.update(SharedSeat(view: $0, candle: call.seat.candle)) })
      ) {
        ForEach(Habitat.allCases, id: \.self) { view in Text(view.rawValue).tag(view) }
      }
      .disabled(call.connecting)
      Button(call.seat.candle ? "Put out candle" : "Light candle") {
        call.update(SharedSeat(view: call.seat.view, candle: !call.seat.candle))
      }.buttonStyle(.bordered).disabled(call.connecting)
      Button(
        preview ? "End preview" : "Leave SharePlay", systemImage: "phone.down.fill",
        role: .destructive
      ) {
        if preview {
          preview = false
          call.seat = SharedSeat()
        } else {
          call.leave()
        }
      }
      if active { Text("Leaving SharePlay keeps your FaceTime call open.").font(.footnote) }
    }
  }
}
