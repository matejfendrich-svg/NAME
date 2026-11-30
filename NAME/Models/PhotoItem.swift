import Foundation
import CoreGraphics

/// Položka timeline: odkaz na soubor na disku. Pořadí je dáno pozicí v poli `AppViewModel.items`.
struct PhotoItem: Identifiable, Equatable {
    let id: UUID
    var url: URL
    /// Barevná značka (čára nad fotkou) — seskupování fotek dle barvy.
    var mark: MarkColor = .none
    /// Volitelná pozice na nekonečné ploše (obrazovka Import, režim „Plocha“).
    var canvasPos: CGPoint?

    var fileName: String { url.lastPathComponent }
    var fileExtension: String { url.pathExtension }

    init(id: UUID = UUID(), url: URL) {
        self.id = id
        self.url = url
    }
}
