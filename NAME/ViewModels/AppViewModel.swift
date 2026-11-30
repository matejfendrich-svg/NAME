import Foundation
import AppKit
import Combine
import UniformTypeIdentifiers
import CoreGraphics

enum Screen: Hashable {
    case importPhotos // „Import“ — první okno: import, výběr, značení, mřížka/plocha
    case timeline
    case export
}

enum RenameMode: Hashable {
    case inPlace
    case copyToFolder
}

/// Hlavní stav aplikace (MVVM, §8). Stav přetrvává při přepínání obrazovek.
/// Mutace @Published probíhají na hlavním vlákně (MainActor.run), čtení EXIF a přejmenování běží na pozadí.
final class AppViewModel: ObservableObject {
    @Published var items: [PhotoItem] = [] { didSet { recomputeRows() } }
    @Published var screen: Screen = .importPhotos
    @Published var config: NamingConfig { didSet { saveConfig(); recomputeRows() } }
    @Published var rows: [RenameRow] = []
    @Published var renameMode: RenameMode = .inPlace { didSet { recomputeRows() } }
    @Published var copyDestination: URL? { didSet { recomputeRows() } }
    @Published var isRenaming = false
    @Published var renameProgress: (done: Int, total: Int)?
    @Published var result: RenameOutcome?
    @Published var notice: String?
    @Published var draggingID: UUID?
    @Published var dropTargetIndex: Int?

    // MARK: - Nové: výběr, značky, nekonečná plocha, In/Out, zoom

    /// Množina vybraných fotek na obrazovce Import (Cmd/klik, výběr více položek).
    @Published var selection: Set<UUID> = []
    /// In/Out body na stránce Export (ID položek); nil = bez omezení.
    @Published var inPointID: UUID? { didSet { recomputeRows() } }
    @Published var outPointID: UUID? { didSet { recomputeRows() } }
    /// Libovolné zvětšení/zmenšení timeline a fotek (posuvník, 0.5–2.5×).
    @Published var thumbnailScale: CGFloat = 1.0

    private(set) var lastRename: [(from: URL, to: URL)] = []

    private let defaultsKey = "cz.matejfendrich-svg.NAME.namingConfig"

    init() {
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let decoded = try? JSONDecoder().decode(NamingConfig.self, from: data) {
            _config = Published(initialValue: decoded)
        } else {
            _config = Published(initialValue: NamingConfig())
        }
    }

    // MARK: - Vkládání souborů (§5.1)

    /// Přidá soubory na konec seznamu; duplicity (stejná cesta) se zahodí.
    func add(urls: [URL]) {
        var known = Set(items.map { $0.url.standardizedFileURL.path })
        for url in urls {
            guard UTType.supportedExtensions.contains(url.pathExtension.lowercased()) else { continue }
            let path = url.standardizedFileURL.path
            guard !known.contains(path) else { continue }
            known.insert(path)
            items.append(PhotoItem(url: url.standardizedFileURL))
        }
    }

    func remove(id: UUID) {
        items.removeAll { $0.id == id }
        selection.remove(id)
    }

    // MARK: - Výběr a značení (obrazovka Import)

    func toggleSelect(_ id: UUID) {
        if selection.contains(id) {
            selection.remove(id)
        } else {
            selection.insert(id)
        }
    }

    func clearSelection() {
        selection.removeAll()
    }

    func setMark(_ mark: MarkColor, for ids: Set<UUID>) {
        for index in items.indices where ids.contains(items[index].id) {
            items[index].mark = mark
        }
    }

    /// Pozice fotky na nekonečné ploše; při prvním zobrazení automatická mřížka.
    func canvasPosition(for item: PhotoItem, index: Int) -> CGPoint {
        if let pos = item.canvasPos {
            return pos
        }
        let columns = 8
        let col = index % columns
        let row = index / columns
        return CGPoint(x: 40 + CGFloat(col) * 190, y: 40 + CGFloat(row) * 170)
    }

    func setCanvasPos(_ id: UUID, _ point: CGPoint) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].canvasPos = point
    }

    // MARK: - Řazení (§5.2)

    func move(id: UUID, to destination: Int) {
        guard let from = items.firstIndex(where: { $0.id == id }) else { return }
        let item = items.remove(at: from)
        let adjusted = destination > from ? destination - 1 : destination
        items.insert(item, at: min(max(adjusted, 0), items.count))
        dropTargetIndex = nil
        draggingID = nil
    }

    /// „Seskupit dle značky“ — stabilní seskupení fotek podle barevné čáry na Timeline.
    /// (Rozhodnutí: seskupení se neděje automaticky při každém přepnutí, ale jen na tlačítko,
    /// protože mění pořadí a tím i číslování.)
    func groupByMark() {
        let order = MarkColor.allCases
        items = items.enumerated().sorted { lhs, rhs in
            let lhsOrder = order.firstIndex(of: lhs.element.mark) ?? 0
            let rhsOrder = order.firstIndex(of: rhs.element.mark) ?? 0
            if lhsOrder != rhsOrder { return lhsOrder < rhsOrder }
            return lhs.offset < rhs.offset
        }.map { $0.element }
        dropTargetIndex = nil
        draggingID = nil
    }

    /// „Seřadit dle EXIF“ — stabilní řazení podle data pořízení; soubory bez data zůstanou na konci.
    /// Čtení EXIF běží mimo hlavní vlákno, aby UI zůstalo plynulé i u stovek fotek.
    func sortByExif() async {
        let snapshot = items
        let decorated = await Task.detached(priority: .userInitiated) {
            snapshot.enumerated().map { (index: $0.offset, item: $0.element, date: ExifDateProvider.date(for: $0.element.url)) }
        }.value
        let sorted = decorated.sorted { lhs, rhs in
            switch (lhs.date, rhs.date) {
            case let (l?, r?): return l < r
            case (nil, nil): return lhs.index < rhs.index
            case (nil, _): return false
            case (_, nil): return true
            }
        }
        await MainActor.run {
            items = sorted.map { $0.item }
            dropTargetIndex = nil
            draggingID = nil
        }
    }

    // MARK: - In/Out rozsah na Exportu

    func toggleIn(_ id: UUID) {
        inPointID = (inPointID == id) ? nil : id
    }

    func toggleOut(_ id: UUID) {
        outPointID = (outPointID == id) ? nil : id
    }

    /// Aktuální In/Out rozsah (včetně krajů); bez značek = všechny položky.
    var renameRange: (start: Int, end: Int)? {
        guard !items.isEmpty else { return nil }
        var start = 0
        var end = items.count - 1
        if let inID = inPointID, let index = items.firstIndex(where: { $0.id == inID }) {
            start = index
        }
        if let outID = outPointID, let index = items.firstIndex(where: { $0.id == outID }) {
            end = index
        }
        if start > end { swap(&start, &end) }
        return (start, min(max(end, start), items.count - 1))
    }

    // MARK: - Návrhy názvů a kolize (§6.2, §6.3, §9.4)

    private func recomputeRows() {
        let fileManager = FileManager.default
        let range = renameRange
        let inRangeIndices: Set<Int> = range.map { Set($0.start...$0.end) } ?? Set(items.indices)
        // „Součástí operace“ jsou jen položky uvnitř In/Out rozsahu.
        let ownPaths = Set(items.enumerated().compactMap { inRangeIndices.contains($0.offset) ? $0.element.url.standardizedFileURL.path : nil })
        var destCounts: [String: Int] = [:]
        var destPaths: [String] = []
        var names: [String] = []
        for (index, item) in items.enumerated() {
            let name = config.proposedName(for: item, index: index)
            let directory: URL
            if renameMode == .copyToFolder, let copyDestination {
                directory = copyDestination
            } else {
                directory = item.url.deletingLastPathComponent()
            }
            let dest = directory.appendingPathComponent(name).standardizedFileURL.path
            if inRangeIndices.contains(index) {
                destCounts[dest, default: 0] += 1
            }
            destPaths.append(dest)
            names.append(name)
        }
        rows = items.enumerated().map { index, item in
            let inRange = inRangeIndices.contains(index)
            // Kolize počítáme jen uvnitř rozsahu: stejný cílový název vícekrát,
            // nebo existující soubor mimo tuto operaci.
            let collides = inRange
                && ((destCounts[destPaths[index]] ?? 0) > 1
                    || (fileManager.fileExists(atPath: destPaths[index]) && !ownPaths.contains(destPaths[index])))
            return RenameRow(
                id: item.id,
                index: index,
                currentName: item.fileName,
                proposedName: names[index],
                collides: collides,
                inRange: inRange
            )
        }
    }

    var canRename: Bool {
        guard let range = renameRange, !isRenaming, config.isValid else { return false }
        let inRangeRows = rows.filter { $0.inRange }
        guard !inRangeRows.isEmpty, !inRangeRows.contains(where: { $0.collides }) else { return false }
        if renameMode == .copyToFolder {
            return copyDestination != nil
        }
        return true
    }

    // MARK: - Provedení přejmenování (§6.4)

    func chooseCopyFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = L("export.chooseFolder")
        if panel.runModal() == .OK {
            copyDestination = panel.urls.first
        }
    }

    func runRename() async {
        guard canRename, let range = renameRange else { return }
        let rangeItems = Array(items[range.start...range.end])
        await MainActor.run {
            isRenaming = true
            renameProgress = (0, rangeItems.count)
            notice = nil
        }
        let proposals = Dictionary(uniqueKeysWithValues: rows.filter { $0.inRange }.map { ($0.id, $0.proposedName) })
        let mode = renameMode
        let destination = copyDestination
        let outcome = await Task.detached(priority: .userInitiated) {
            RenameService.perform(items: rangeItems, proposals: proposals, mode: mode, destination: destination) { done, total in
                Task { @MainActor in
                    self.renameProgress = (done, total)
                }
            }
        }.value
        await MainActor.run {
            lastRename = outcome.renamed
            if mode == .inPlace {
                for move in outcome.renamed {
                    if let index = items.firstIndex(where: { $0.url.standardizedFileURL.path == move.from.standardizedFileURL.path }) {
                        items[index].url = move.to
                    }
                }
            }
            result = outcome
            renameProgress = nil
            isRenaming = false
        }
    }

    /// Undo (§11, ot. 5): vrátí původní názvy po přejmenování na místě.
    func undoLastRename() async {
        let moves = lastRename
        guard !moves.isEmpty else { return }
        let failures = await Task.detached(priority: .userInitiated) {
            RenameService.undo(moves: moves)
        }.value
        await MainActor.run {
            for move in moves {
                if let index = items.firstIndex(where: { $0.url.standardizedFileURL.path == move.to.standardizedFileURL.path }) {
                    items[index].url = move.from
                }
            }
            notice = failures.isEmpty
                ? L("undo.done")
                : String(format: L("undo.partial"), failures.count)
        }
    }

    /// „Zpět na Timeline“ po dokončení (§6.4): vyčistí relaci.
    func backToTimeline() {
        items = []
        result = nil
        notice = nil
        lastRename = []
        selection.removeAll()
        inPointID = nil
        outPointID = nil
        draggingID = nil
        dropTargetIndex = nil
        screen = .timeline
    }

    // MARK: - Persistence konfigurace (§6.2)

    private func saveConfig() {
        guard let data = try? JSONEncoder().encode(config) else { return }
        UserDefaults.standard.set(data, forKey: defaultsKey)
    }
}
