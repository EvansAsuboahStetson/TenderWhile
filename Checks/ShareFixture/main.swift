import SwiftUI
import UIKit

class Host: UIViewController {
  override func viewDidLoad() {
    view.backgroundColor = .systemBackground
    let stack = UIStackView()
    stack.axis = .vertical
    for title in ["Text", "Picture"] {
      let button = UIButton(type: .system)
      button.setTitle(title, for: .normal)
      button.addAction(
        UIAction { _ in
          let photo = UIGraphicsImageRenderer(size: CGSize(width: 300, height: 400)).image { ctx in
            UIColor.systemIndigo.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 300, height: 400))
            ("Sample" as NSString).draw(
              at: CGPoint(x: 100, y: 200), withAttributes: [.foregroundColor: UIColor.white])
          }
          let item: Any = title == "Text" ? "Example from the share sheet" as Any : photo as Any
          self.present(
            UIActivityViewController(activityItems: [item], applicationActivities: nil),
            animated: true)
        }, for: .touchUpInside)
      stack.addArrangedSubview(button)
    }
    stack.frame = CGRect(x: 40, y: 160, width: 250, height: 160)
    view.addSubview(stack)
  }
}
struct Wrapped: UIViewControllerRepresentable {
  func makeUIViewController(context: Context) -> Host { Host() }
  func updateUIViewController(_ controller: Host, context: Context) {}
}
struct Sample: App { var body: some Scene { WindowGroup { Wrapped() } } }
Sample.main()
