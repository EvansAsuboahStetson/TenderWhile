import SwiftUI

struct FirstVisit: View {
  let choose: (VisitIntention) -> Void
  @Environment(\.dynamicTypeSize) private var size
  private let cream = Light.midnight.ink
  private let gold = Color(red: 1, green: 0.77, blue: 0.49)

  var body: some View {
    GeometryReader { bounds in
      ScrollView {
        VStack(spacing: 0) {
          Text("tenderwhile.")
            .font(.system(.largeTitle, design: .serif).weight(.medium))
            .accessibilityAddTraits(.isHeader)
          Text("A little time away from the world to be with whatever your heart holds.")
            .font(.system(.callout, design: .serif)).multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true).padding(.top, 8)
          Spacer(minLength: 12)
          if let picture = Light.welcomePicture {
            let side = min(bounds.size.width * 0.56, bounds.size.height * 0.27)
            Image(uiImage: picture).resizable().scaledToFill()
              .frame(width: side, height: side)
              .clipShape(
                UnevenRoundedRectangle(
                  topLeadingRadius: side / 2,
                  bottomLeadingRadius: 10, bottomTrailingRadius: 10, topTrailingRadius: side / 2)
              )
              .accessibilityHidden(true)
          }
          Spacer(minLength: 16)
          Text("Whatever brings you here, there’s room for it.")
            .font(.system(.title2, design: .serif)).multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true).padding(.bottom, 14)
          VStack(spacing: 0) {
            path(.someone, "Someone I miss", "A place to feel close again.", "heart")
            Divider()
            path(
              .memory, "Something I want to remember", "Keep a meaningful part of your life.",
              "photo")
            Divider()
            path(.myself, "Just myself", "Somewhere to be without expectations.", "chair")
          }.padding(.horizontal, 16)
            .background(cream.opacity(0.075), in: RoundedRectangle(cornerRadius: 22))
          Button("I’m not sure yet — let me explore.") { choose(.explore) }
            .font(.callout).foregroundStyle(gold).padding(.vertical, 12)
            .frame(minHeight: 48).accessibilityIdentifier("welcome.explore")
        }
        .buttonStyle(.plain).padding(.horizontal, size.isAccessibilitySize ? 16 : 24)
        .padding(.top, 16).frame(maxWidth: 520, minHeight: bounds.size.height)
        .frame(maxWidth: .infinity)
      }.scrollBounceBehavior(.basedOnSize)
    }
    .foregroundStyle(cream).preferredColorScheme(.dark)
    .background(
      LinearGradient(
        colors: [Color(red: 0.19, green: 0.14, blue: 0.12), Light.midnight.wall],
        startPoint: .top, endPoint: .bottom
      ).ignoresSafeArea())
  }

  private func path(_ intent: VisitIntention, _ title: String, _ detail: String, _ symbol: String)
    -> some View
  {
    Button {
      choose(intent)
    } label: {
      HStack(spacing: 12) {
        if !size.isAccessibilitySize {
          Image(systemName: symbol).frame(width: 22).foregroundStyle(gold).accessibilityHidden(true)
        }
        VStack(alignment: .leading, spacing: 4) {
          Text(title).font(.headline)
          Text(detail).font(.subheadline).foregroundStyle(cream.opacity(0.85))
        }.fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 0)
      }.multilineTextAlignment(.leading).padding(.vertical, 13).contentShape(Rectangle())
    }.accessibilityIdentifier("welcome." + intent.rawValue)
  }
}
