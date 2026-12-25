import Foundation

// A place-local index. Titles never contain the text of a memory or a name.
struct MemoryRow: Identifiable {
  enum Kind: Int {
    case letter, photos, stone, recording, envelope, chairVoice
  }
  struct ID: Hashable {
    let kind: Kind
    let source: UUID
  }
  let kind: Kind
  let source: UUID
  let date: Date
  var prints = 0
  var id: ID { ID(kind: kind, source: source) }
  var title: String {
    switch kind {
    case .letter: "Letter"
    case .photos: prints == 1 ? "Photograph" : "\(prints) photographs"
    case .stone: "Stone note"
    case .recording, .chairVoice: "Voice note"
    case .envelope: "Envelope"
    }
  }
}

extension RoomRecord {
  func offersIntroduction(personal: Bool, hasMail: Bool) -> Bool {
    !personal && !hasMail && things.isEmpty && chair == Chair() && tray == Tray()
  }

  func memories(envelopes: [(UUID, Date)]) -> [MemoryRow] {
    var rows = chair.words.map {
      MemoryRow(kind: $0.voice == nil ? .letter : .chairVoice, source: $0.id, date: $0.date)
    }
    rows += chair.sheets.map {
      MemoryRow(kind: .photos, source: $0.id, date: $0.date, prints: $0.prints.count)
    }
    rows += tray.entries.map {
      MemoryRow(kind: $0.voice == nil ? .stone : .recording, source: $0.id, date: $0.date)
    }
    rows += envelopes.map { MemoryRow(kind: .envelope, source: $0.0, date: $0.1) }
    return rows.sorted {
      if $0.date != $1.date { return $0.date > $1.date }
      if $0.kind != $1.kind { return $0.kind.rawValue < $1.kind.rawValue }
      return $0.source.uuidString < $1.source.uuidString
    }
  }
}

extension Tray {
  enum NoteRoute { case record, resumeWriting, resumeVoice, empty }
  var noteRoute: NoteRoute {
    if empty { return .empty }
    switch draft {
    case .writing: return .resumeWriting
    case .voice: return .resumeVoice
    case nil: return .record
    }
  }
}

enum MemoryFilter: String, CaseIterable {
  case all = "All memories"
  case writing = "Letters and notes"
  case photos = "Photographs"
  case recordings = "Voice notes"
  case envelopes = "Envelopes"

  func includes(_ row: MemoryRow) -> Bool {
    switch self {
    case .all: true
    case .writing: row.kind == .letter || row.kind == .stone
    case .photos: row.kind == .photos
    case .recordings: row.kind == .recording || row.kind == .chairVoice
    case .envelopes: row.kind == .envelope
    }
  }
}

struct MemoryMonth: Identifiable {
  let id: Date
  var rows: [MemoryRow]
}

extension MemoryFilter {
  // The place index is newest first. Keep its order within each local calendar month.
  func months(in rows: [MemoryRow], calendar: Calendar = .current) -> [MemoryMonth] {
    var result: [MemoryMonth] = []
    for row in rows where includes(row) {
      let start = calendar.dateInterval(of: .month, for: row.date)?.start ?? row.date
      if result.last?.id != start {
        result.append(MemoryMonth(id: start, rows: []))
      }
      result[result.count - 1].rows.append(row)
    }
    return result
  }
}
