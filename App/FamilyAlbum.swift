import CloudKit
import SwiftUI

struct FamilyCredit: View {
  let label: String
  let date: Date?

  var body: some View {
    HStack(spacing: 10) {
      Image(systemName: "person.fill").font(.caption)
        .frame(width: 32, height: 32).background(.primary.opacity(0.08), in: Circle())
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text(verbatim: label).font(.subheadline.weight(.semibold))
        if let date { Text(date, style: .date).font(.caption).foregroundStyle(.secondary) }
      }
    }.accessibilityElement(children: .combine)
  }
}

struct FamilyAlbum: View {
  let title: String
  let records: [CKRecord]
  let credit: (CKRecord) -> String
  @Binding var page: Int
  let store: FamilyStore
  let room: FamilyRoom
  @Binding var favourites: Set<String>
  let star: (String) -> Void
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduced
  private let paper = Color(red: 0.99, green: 0.96, blue: 0.89)

  var body: some View {
    let reduced = self.reduced
    VStack(spacing: 12) {
      HStack {
        VStack(alignment: .leading, spacing: 4) {
          Text("FAMILY ALBUM").font(.caption2.bold()).tracking(2).foregroundStyle(paper)
          Text(verbatim: title).font(.system(.title2, design: .serif)).lineLimit(2)
        }
        Spacer()
        if records.indices.contains(page) {
          let id = records[page].recordID.recordName
          Button {
            star(id)
          } label: {
            Image(systemName: favourites.contains(id) ? "heart.fill" : "heart")
              .frame(width: 44, height: 44)
          }.accessibilityLabel(
            favourites.contains(id) ? "Remove from favourites" : "Add to favourites")
        }
        Button("Close album", systemImage: "xmark") { dismiss() }
          .labelStyle(.iconOnly).frame(width: 44, height: 44).background(
            .thinMaterial, in: Circle())
      }.padding(.horizontal, 24)
      TabView(selection: $page) {
        ForEach(records.indices, id: \.self) { index in
          GeometryReader { area in
            ScrollView {
              printCard(records[index], height: area.size.height, active: index == page)
                .frame(maxWidth: 520).padding(.horizontal, 28).padding(.vertical, 22)
                .frame(maxWidth: .infinity, minHeight: area.size.height)
            }.scrollBounceBehavior(.basedOnSize)
          }.visualEffect { content, proxy in
            let progress = proxy.frame(in: .named("FamilyPages")).minX / max(1, proxy.size.width)
            return content.rotation3DEffect(
              .degrees(Double(max(-1, min(1, progress))) * (reduced ? 0 : 28)),
              axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0.35)
          }.tag(index)
        }
      }.coordinateSpace(name: "FamilyPages").tabViewStyle(.page(indexDisplayMode: .never))
      HStack {
        arrow(-1)
        Spacer()
        Text("\(page + 1) of \(records.count)").font(.subheadline.monospacedDigit())
        Spacer()
        arrow(1)
      }.padding(.horizontal, 28)
    }
    .padding(.vertical, 12).foregroundStyle(.white).colorScheme(.dark)
    .background {
      ZStack {
        Color(red: 0.14, green: 0.09, blue: 0.06)
        if let dock = UIImage(named: "Dock") {
          Image(uiImage: dock).resizable().scaledToFill().blur(radius: 14).opacity(0.32)
        }
        LinearGradient(
          colors: [.black.opacity(0.4), .clear, .black.opacity(0.65)],
          startPoint: .top, endPoint: .bottom)
      }.ignoresSafeArea()
    }
  }

  private func arrow(_ direction: Int) -> some View {
    let enabled = records.indices.contains(page + direction)
    return Button {
      withAnimation(reduced ? nil : .easeInOut(duration: 0.28)) { page += direction }
    } label: {
      Image(systemName: direction < 0 ? "arrow.left" : "arrow.right")
        .frame(width: 48, height: 48).background(.white.opacity(0.14), in: Circle())
    }
    .accessibilityLabel(direction < 0 ? "Previous memory" : "Next memory")
    .disabled(!enabled).opacity(enabled ? 1 : 0.35)
  }

  private func printCard(_ record: CKRecord, height: CGFloat, active: Bool) -> some View {
    VStack(alignment: .leading, spacing: 16) {
      FamilyMediaPage(record: record, store: store, room: room, active: active, height: height).id(
        record.recordID)
      if let words = record["words"] as? String, !words.isEmpty {
        Text(verbatim: words).font(.system(.title3, design: .serif)).lineSpacing(5)
          .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 6)
      }
      Divider()
      FamilyCredit(label: credit(record), date: record.creationDate).padding(.horizontal, 6)
    }
    .foregroundStyle(Color(red: 0.21, green: 0.14, blue: 0.09))
    .padding(15).padding(.bottom, 6)
    .padding(.leading, 7)
    .background {
      RoundedRectangle(cornerRadius: 5).fill(paper)
        .overlay(alignment: .leading) {
          LinearGradient(
            colors: [.brown.opacity(0.36), .brown.opacity(0.05), .clear], startPoint: .leading,
            endPoint: .trailing
          )
          .frame(width: 18)
        }
        .overlay(alignment: .leading) {
          ForEach([-1.0, 1.0], id: \.self) { offset in
            Capsule().fill(
              LinearGradient(
                colors: [.brown, .yellow.opacity(0.6), .brown], startPoint: .top, endPoint: .bottom)
            )
            .frame(width: 19, height: 5).offset(x: -8, y: offset * 48)
          }
        }
    }
    .background {
      RoundedRectangle(cornerRadius: 6).fill(Color(red: 0.78, green: 0.65, blue: 0.49)).offset(
        x: 3, y: 3)
      RoundedRectangle(cornerRadius: 10)
        .fill(
          LinearGradient(
            colors: [
              Color(red: 0.39, green: 0.19, blue: 0.11), Color(red: 0.23, green: 0.1, blue: 0.05),
            ],
            startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .overlay(
          RoundedRectangle(cornerRadius: 8).inset(by: 3).stroke(
            .orange.opacity(0.43), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
        )
        .padding(-10).zIndex(-1)
    }
    .compositingGroup()
    .shadow(color: .black.opacity(0.2), radius: 10, y: 6)
    .environment(\.colorScheme, .light)
  }
}
