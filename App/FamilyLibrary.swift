import CloudKit
import SwiftUI

struct FamilyHearth: View {
  let title: String
  let notice: String?
  let lit: Bool
  let writable: Bool
  let candle: () -> Void
  let open: () -> Void
  @Binding var shelf: FamilyShelf
  @Environment(\.accessibilityReduceMotion) private var reduced
  var body: some View {
    VStack(spacing: 0) {
      GeometryReader { proxy in
        let w = proxy.size.width
        let side = w * 0.77
        ZStack(alignment: .topLeading) {
          if let tile = Light.familyPicture {
            Image(uiImage: tile).resizable().frame(width: w, height: w).offset(y: -w * 0.19)
          }
          LinearGradient(
            colors: [.black.opacity(0.56), .clear, .clear, .black.opacity(0.7)], startPoint: .top,
            endPoint: .bottom
          )
          .frame(width: w, height: side)
          Text(verbatim: title).font(.system(.title2, design: .serif, weight: .medium)).lineLimit(2)
            .frame(width: w * 0.61, alignment: .trailing).multilineTextAlignment(.trailing)
            .offset(x: w * 0.34, y: 16).shadow(radius: 3)
          Button(action: candle) {
            OutdoorCandle(lit: lit, moving: !reduced).frame(width: w * 0.075, height: w * 0.115)
              .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
          }.position(x: w * 0.236, y: w * 0.396)
            .disabled(!writable).accessibilityLabel(
              lit ? "Put out family candle" : "Light family candle")
          if let notice {
            Button(action: open) {
              ClosedEnvelope().frame(width: w * 0.175, height: w * 0.115)
                .rotation3DEffect(.degrees(61), axis: (x: 1, y: 0, z: 0), perspective: 0.35)
                .rotationEffect(.degrees(-4))
                .shadow(color: .black.opacity(0.55), radius: 1.4, y: 2)
                .frame(minHeight: 44).contentShape(Rectangle())
            }.position(x: w * 0.52, y: w * 0.463).accessibilityLabel(notice)
          }
        }
      }.aspectRatio(1 / 0.77, contentMode: .fit).clipped()
        .overlay(alignment: .bottomLeading) {
          if let notice {
            Button(action: open) {
              Label(notice, systemImage: "envelope.open").font(.subheadline.weight(.medium))
                .lineLimit(2).padding(14)
            }
          } else {
            Label(
              lit ? "The family candle is lit" : "Family room",
              systemImage: lit ? "flame.fill" : "house"
            )
            .font(.footnote).padding(14)
          }
        }
      HStack(spacing: 0) {
        ForEach([FamilyShelf.photo, .note, .audio, .video, .all], id: \.self) { item in
          Button {
            shelf = item
          } label: {
            VStack(spacing: 7) {
              Image(systemName: item.icon).font(.title3).frame(height: 26)
              Text(item.rawValue).font(.caption2).minimumScaleFactor(0.75)
            }.frame(maxWidth: .infinity).padding(.vertical, 12).contentShape(Rectangle())
          }.foregroundStyle(shelf == item ? Color.orange : Color.white)
            .accessibilityAddTraits(shelf == item ? .isSelected : [])
        }
      }.padding(.horizontal, 4)
    }.foregroundStyle(.white).background(Color(red: 0.19, green: 0.11, blue: 0.08))
      .buttonStyle(.plain).clipShape(RoundedRectangle(cornerRadius: 20))
  }
}

struct FamilyLibrary<Header: View, Composer: View>: View {
  let room: FamilyRoom
  let store: FamilyStore
  let remove: (CKRecord) -> Void
  @ViewBuilder let header: () -> Header
  @ViewBuilder let composer: () -> Composer
  @State private var shelf = FamilyShelf.recent
  @State private var author: String?
  @State private var year: Int?
  @State private var volume: Int?
  @State private var favourites: Set<String> = []
  @State private var seen: Set<String> = []
  @State private var album: [String] = []
  @State private var page = 0
  @State private var showing = false
  @Environment(\.scenePhase) private var phase
  private var key: String { "family.\(store.account).\(room.id.ownerName).\(room.id.zoneName)." }
  private var unread: CKRecord? {
    store.entries.first { !room.mine($0) && !seen.contains($0.recordID.recordName) }
  }
  private func mark(_ id: String) {
    if seen.insert(id).inserted { UserDefaults.standard.set(Array(seen), forKey: key + "seen") }
  }
  private func star(_ id: String) {
    if !favourites.insert(id).inserted { favourites.remove(id) }
    UserDefaults.standard.set(Array(favourites), forKey: key + "stars")
  }
  private func open(_ ids: [String], _ index: Int) {
    guard ids.indices.contains(index) else { return }
    album = ids
    page = index
    showing = true
  }
  private func reset() {
    author = nil
    year = nil
    volume = nil
  }
  var body: some View {
    let library = FamilyVolumes(
      store.index, shelf: shelf, author: author, year: year, favourites: favourites)
    let number = min(volume ?? library.count, library.count)
    let ids = library.volume(number).map(\.id)
    let letter = unread
    List {
      header()
      Section {
        VStack(spacing: 0) {
          if room.share != nil {
            WatchInvitation(channel: WatchRoom(room: room, store: store))
          }
          FamilyHearth(
            title: room.title, notice: letter.map { room.sender($0) + " left a memory" },
            lit: store.lit, writable: room.writable, candle: { store.toggleCandle(room) },
            open: { if let letter { open([letter.recordID.recordName], 0) } }, shelf: $shelf
          )
        }
        .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
      }
      composer()
      Section {
        HStack {
          Menu {
            ForEach(FamilyShelf.allCases, id: \.self) { item in
              Button(item.rawValue, systemImage: item.icon) {
                reset()
                shelf = item
              }
            }
          } label: {
            Label(shelf.rawValue, systemImage: shelf.icon).font(.headline)
          }
          Spacer()
          Menu {
            Button("All people and years") {
              reset()
              shelf = .all
            }
            Menu("By person") {
              ForEach(store.authors.keys.sorted(), id: \.self) { id in
                Button(store.authors[id] ?? "Family member") {
                  author = id
                  volume = nil
                  if shelf == .recent { shelf = .all }
                }
              }
            }
            Menu("By year") {
              ForEach(store.years, id: \.self) { value in
                Button(String(value)) {
                  year = value
                  volume = nil
                  if shelf == .recent { shelf = .all }
                }
              }
            }
          } label: {
            Label("Filter", systemImage: "line.3.horizontal.decrease.circle")
          }
        }.buttonStyle(.borderless)
        if shelf == .recent || shelf == .stars || shelf == .anniversary {
          HStack {
            ForEach([FamilyShelf.recent, .stars, .anniversary], id: \.self) { choice in
              Button {
                reset()
                shelf = choice
              } label: {
                VStack(spacing: 5) {
                  Image(systemName: choice.icon)
                  Text(choice == .recent ? "Recent" : choice.rawValue).font(.caption)
                }.frame(maxWidth: .infinity, minHeight: 44)
                  .foregroundStyle(shelf == choice ? Color.brown : Color.secondary)
              }.buttonStyle(.plain).accessibilityAddTraits(shelf == choice ? .isSelected : [])
            }
          }
        }
        if author != nil || year != nil {
          Button {
            reset()
          } label: {
            Label(
              [author.flatMap { store.authors[$0] }, year.map(String.init)].compactMap { $0 }
                .joined(
                  separator: " • "), systemImage: "xmark.circle")
          }
        }
        if library.count > 1 {
          ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 8) {
              ForEach((1...library.count).reversed(), id: \.self) { n in
                Button {
                  volume = n
                } label: {
                  VStack(spacing: 5) {
                    Rectangle().frame(height: 1)
                    Text("VOL").font(.caption2).tracking(2)
                    Text(String(n)).font(.system(.title3, design: .serif))
                    Rectangle().frame(height: 1)
                  }.padding(8).frame(width: 62).foregroundStyle(.white)
                    .background(
                      LinearGradient(
                        colors: [.black.opacity(0.42), .clear, .black.opacity(0.18)],
                        startPoint: .leading, endPoint: .trailing)
                    )
                    .background(
                      n == number ? Color.brown : Color(red: 0.19, green: 0.31, blue: 0.29),
                      in: RoundedRectangle(cornerRadius: 5))
                }.buttonStyle(.plain).accessibilityLabel("Volume \(n)").accessibilityAddTraits(
                  n == number ? .isSelected : [])
              }
            }
          }
        }
        if ids.isEmpty {
          Text(
            store.entries.isEmpty
              ? "Leave the first memory for this room." : "No memories in this selection."
          )
          .foregroundStyle(.secondary)
        } else {
          ForEach(ids, id: \.self) { id in
            if let item = store.byID[id] {
              HStack(spacing: 12) {
                Button {
                  open(ids, ids.firstIndex(of: id) ?? 0)
                } label: {
                  HStack(spacing: 12) {
                    FamilyThumbnail(record: item, store: store, room: room)
                    VStack(alignment: .leading, spacing: 4) {
                      if let words = item["words"] as? String, !words.isEmpty {
                        Text(verbatim: words).lineLimit(2).font(.system(.body, design: .serif))
                      }
                      Text(verbatim: room.credit(item)).font(.subheadline.weight(.medium))
                      if let date = item.creationDate {
                        Text(date, style: .date).font(.caption).foregroundStyle(.secondary)
                      }
                    }
                    Spacer(minLength: 0)
                  }.contentShape(Rectangle())
                }
                Button {
                  star(id)
                } label: {
                  Image(systemName: favourites.contains(id) ? "heart.fill" : "heart")
                    .foregroundStyle(
                      .brown
                    ).frame(width: 44, height: 44)
                }.accessibilityLabel(
                  favourites.contains(id) ? "Remove from favourites" : "Add to favourites")
              }.buttonStyle(.plain)
                .swipeActions {
                  if room.owned || (room.mine(item) && room.writable) {
                    Button("Delete memory", role: .destructive) { remove(item) }
                  }
                }.contextMenu {
                  if room.owned || (room.mine(item) && room.writable) {
                    Button("Delete memory", role: .destructive) { remove(item) }
                  }
                }
            }
          }
          if shelf == .recent && store.entries.count > 5 {
            Button("Browse all memories", systemImage: "books.vertical") {
              reset()
              shelf = .all
            }
          }
        }
      } footer: {
        if shelf == .stars { Text("Favourites stay on this device.") }
        if shelf == .anniversary { Text("Added on this date in earlier years.") }
        if room.writable {
          Button(store.lit ? "Put out family candle" : "Light family candle") {
            store.toggleCandle(room)
          }
        }
      }
    }
    .onChange(of: key, initial: true) { _, value in
      favourites = Set(UserDefaults.standard.stringArray(forKey: value + "stars") ?? [])
      seen = Set(UserDefaults.standard.stringArray(forKey: value + "seen") ?? [])
    }
    .onChange(of: shelf) { _, value in
      volume = nil
      if value == .note || value == .photo { store.classify(room) }
    }
    .onChange(of: store.index.map(\.id)) { _, _ in
      guard showing else { return }
      let current = album.indices.contains(page) ? album[page] : ""
      album = album.filter { store.byID[$0] != nil }
      page = album.firstIndex(of: current) ?? 0
      if album.isEmpty { showing = false }
    }
    .fullScreenCover(isPresented: $showing) {
      let records = album.compactMap { store.byID[$0] }
      if !records.isEmpty {
        FamilyAlbum(
          title: room.title, records: records, credit: room.credit, page: $page, store: store,
          room: room, favourites: $favourites, star: star
        )
        .onChange(of: page, initial: true) { _, n in if album.indices.contains(n) { mark(album[n]) }
        }
        .privacySensitive().overlay { if phase != .active { Color.black.ignoresSafeArea() } }
      }
    }
  }
}
