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
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduced
  private let paper = Color(red: 0.99, green: 0.96, blue: 0.89)

  var body: some View {
    VStack(spacing: 12) {
      HStack {
        VStack(alignment: .leading, spacing: 4) {
          Text("FAMILY ALBUM").font(.caption2.bold()).tracking(2).foregroundStyle(paper)
          Text(verbatim: title).font(.system(.title2, design: .serif)).lineLimit(2)
        }
        Spacer()
        Button("Close album", systemImage: "xmark") { dismiss() }
          .labelStyle(.iconOnly).frame(width: 44, height: 44).background(
            .thinMaterial, in: Circle())
      }.padding(.horizontal, 24)
      TabView(selection: $page) {
        ForEach(records.indices, id: \.self) { index in
          GeometryReader { area in
            ScrollView {
              printCard(records[index], height: area.size.height)
                .frame(maxWidth: 520).padding(.horizontal, 28).padding(.vertical, 22)
                .frame(maxWidth: .infinity, minHeight: area.size.height)
            }.scrollBounceBehavior(.basedOnSize)
          }.tag(index)
        }
      }.tabViewStyle(.page(indexDisplayMode: .never))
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
        Image("Dock").resizable().scaledToFill().blur(radius: 14).opacity(0.32)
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

  private func printCard(_ record: CKRecord, height: CGFloat) -> some View {
    VStack(alignment: .leading, spacing: 16) {
      if let bytes = record["picture"] as? Data, let image = UIImage(data: bytes) {
        Image(uiImage: image).resizable().scaledToFit()
          .frame(maxWidth: .infinity, maxHeight: height * 0.62)
          .accessibilityLabel("Family photograph")
      } else {
        Image(systemName: "quote.opening").font(.largeTitle).foregroundStyle(.brown)
          .accessibilityHidden(true)
      }
      if let words = record["words"] as? String, !words.isEmpty {
        Text(verbatim: words).font(.system(.title3, design: .serif)).lineSpacing(5)
          .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 6)
      }
      Divider()
      FamilyCredit(label: credit(record), date: record.creationDate).padding(.horizontal, 6)
    }
    .foregroundStyle(Color(red: 0.21, green: 0.14, blue: 0.09))
    .padding(15).padding(.bottom, 6)
    .background(paper, in: RoundedRectangle(cornerRadius: 8))
    .background {
      if records.count > 1 {
        RoundedRectangle(cornerRadius: 8).fill(Color(red: 0.79, green: 0.69, blue: 0.55))
          .rotationEffect(.degrees(-2)).offset(y: 5)
      }
    }
    .compositingGroup()
    .shadow(color: .black.opacity(0.2), radius: 10, y: 6)
    .environment(\.colorScheme, .light)
  }
}
