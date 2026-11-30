import SwiftUI

/// Barevná značka (čára nad fotkou) pro seskupování fotografií.
/// Pozn.: původní specifikace byla čistě černobílá; uživatel výslovně požaduje
/// „volitelné barvy“ čar nad fotkami (seznam požadavků ze dne 2026-11-30), proto
/// je tato paleta výjimka z palety — červená #D40000 zůstává zároveň barvou chyb.
enum MarkColor: String, CaseIterable, Codable, Hashable {
    case none
    case red
    case orange
    case yellow
    case green
    case blue
    case purple

    var color: Color {
        switch self {
        case .none: return .clear
        case .red: return Color(hex: 0xD40000)
        case .orange: return Color(hex: 0xFF9500)
        case .yellow: return Color(hex: 0xFFCC00)
        case .green: return Color(hex: 0x34C759)
        case .blue: return Color(hex: 0x0A84FF)
        case .purple: return Color(hex: 0xAF52DE)
        }
    }

    var label: String { L("mark.\(rawValue)") }
}
