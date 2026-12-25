"""Keep the offline guard for private memories and review each family exception."""
from pathlib import Path
import re

# Exact lines only. A new call in the same file must still trigger review.
reviewed = {
    "App/FamilyMedia.swift": {
        'deinit { try? FileManager.default.removeItem(at: url) }',
        'let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)',
        'try FileManager.default.copyItem(at: source, to: url)',
        'try FileManager.default.setAttributes(',
    },
    "App/FamilyLibrary.swift": {
        'if seen.insert(id).inserted { UserDefaults.standard.set(Array(seen), forKey: key + "seen") }',
        'UserDefaults.standard.set(Array(favourites), forKey: key + "stars")',
        'favourites = Set(UserDefaults.standard.stringArray(forKey: value + "stars") ?? [])',
        'seen = Set(UserDefaults.standard.stringArray(forKey: value + "seen") ?? [])',
    },
    "App/FamilyWatchSignal.swift": {
        'private var socket: URLSessionWebSocketTask?',
        'let task = URLSession.shared.webSocketTask(with: url)',
    },
}
storage = re.compile(r"FileManager|applicationSupportDirectory|Data\(contentsOf:")
network = re.compile(r"URLSession|import Network|https?://|UserDefaults|NSLog|print\(")
errors = []
for root in ("App", "Room", "Share", "ShareCore"):
    for path in Path(root).rglob("*.swift"):
        allowed = reviewed.get(str(path), set()).copy()
        for n, line in enumerate(path.read_text().splitlines(), 1):
            if line.strip() in allowed:
                allowed.remove(line.strip())
                continue
            if network.search(line) or (str(path) != "App/Storage/ChairFile.swift" and storage.search(line)):
                errors.append(f"{path}:{n}: Review network, persistence or logging: {line.strip()}")
if errors:
    raise SystemExit("\n".join(errors))
