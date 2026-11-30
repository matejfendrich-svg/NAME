import SwiftUI

/// Obrazovka Export (§6) — nahoře timeline všech fotek (s In/Out body a zoomem),
/// konfigurace pojmenování, tabulka přejmenování a provedení operace.
struct ExportView: View {
    @ObservedObject var vm: AppViewModel
    @Environment(\.theme) private var theme

    private var stripHeight: CGFloat { 96 * vm.thumbnailScale }

    var body: some View {
        Group {
            if vm.items.isEmpty {
                emptyState
            } else if let outcome = vm.result {
                CompletionView(vm: vm, outcome: outcome)
            } else {
                mainContent
            }
        }
    }

    // §9.1: prázdná timeline — výzva k návratu.
    private var emptyState: some View {
        VStack(spacing: 16) {
            Spacer()
            Text(L("export.empty"))
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(theme.textSecondary)
            Button(L("export.backToTimeline")) {
                vm.screen = .timeline
            }
            .buttonStyle(PrimaryButtonStyle())
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var mainContent: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 16) {
                timelinePreview
                ConfigPanel(vm: vm)
                RenameTable(vm: vm)
                if let notice = vm.notice {
                    Text(notice)
                        .font(.system(size: 12))
                        .foregroundStyle(theme.textSecondary)
                }
            }
            .padding(24)
        }
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 12) {
                AppSegmentedControl(selection: $vm.renameMode, options: [
                    (.inPlace, L("export.mode.inPlace")),
                    (.copyToFolder, L("export.mode.copy")),
                ])
                if vm.renameMode == .copyToFolder {
                    Button(vm.copyDestination?.lastPathComponent ?? L("export.chooseFolder")) {
                        vm.chooseCopyFolder()
                    }
                    .buttonStyle(BorderedButtonStyle())
                    if vm.copyDestination == nil {
                        Text(L("export.folderNone"))
                            .font(.system(size: 12))
                            .foregroundStyle(theme.danger)
                    }
                }
                Spacer()
                renameButton
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .background(theme.background)
            .overlay(
                Rectangle()
                    .fill(theme.border)
                    .frame(height: 1),
                alignment: .top
            )
        }
    }

    /// §6.1 upraveno dle požadavku: Export jako timeline — vodorovná páska všech fotek
    /// s návrhy názvů, In/Out body (přejmenuje se jen úsek mezi nimi) a zoomem.
    /// Aktualizuje se v reálném čase při každé změně konfigurace.
    private var timelinePreview: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Text(L("export.previewTitle"))
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(theme.textPrimary)
                Text(rangeText)
                    .font(.system(size: 12).monospaced())
                    .foregroundStyle(theme.textSecondary)
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: "minus").foregroundStyle(theme.textSecondary)
                    Slider(value: $vm.thumbnailScale, in: 0.5...2.5).frame(width: 100)
                    Image(systemName: "plus").foregroundStyle(theme.textSecondary)
                }
                .font(.system(size: 12))
            }
            ScrollView(.horizontal, showsIndicators: true) {
                LazyHStack(alignment: .top, spacing: 12) {
                    ForEach(vm.rows) { row in
                        let item = vm.items[row.index]
                        ExportStripCard(
                            row: row,
                            item: item,
                            height: stripHeight,
                            isIn: vm.inPointID == item.id,
                            isOut: vm.outPointID == item.id,
                            onToggleIn: { vm.toggleIn(item.id) },
                            onToggleOut: { vm.toggleOut(item.id) }
                        )
                    }
                }
                .padding(.vertical, 4)
            }
            .frame(height: stripHeight + 44)
        }
    }

    private var rangeText: String {
        guard let range = vm.renameRange else { return L("export.all") }
        return String(format: L("export.range"), range.start + 1, range.end + 1)
    }

    /// §6.4: černé tlačítko v pravé dolní části; během operace indikátor průběhu, neaktivní.
    private var renameButton: some View {
        Button {
            Task { await vm.runRename() }
        } label: {
            HStack(spacing: 8) {
                if vm.isRenaming, let progress = vm.renameProgress {
                    ProgressView()
                        .controlSize(.small)
                    Text("\(L("export.renaming")) \(progress.done)/\(progress.total)")
                } else {
                    Text(L("export.rename"))
                }
            }
        }
        .buttonStyle(PrimaryButtonStyle())
        .disabled(!vm.canRename)
    }
}

/// Karta v timeline-pásce na Exportu: čára značky, miniatura (oříznutá), návrh názvu
/// a tlačítka In/Out pro výběr úseku k přejmenování.
struct ExportStripCard: View {
    @Environment(\.theme) private var theme
    let row: RenameRow
    let item: PhotoItem
    let height: CGFloat
    let isIn: Bool
    let isOut: Bool
    let onToggleIn: () -> Void
    let onToggleOut: () -> Void

    @State private var aspect: CGFloat = 1.5

    var body: some View {
        let width = max(60, min(height * 2.2, height * aspect))
        VStack(spacing: 4) {
            Rectangle()
                .fill(item.mark.color)
                .frame(width: width, height: 5)
            ZStack(alignment: .topTrailing) {
                ThumbnailView(url: item.url, height: height)
                    .frame(width: width, height: height)
                    .clipped() // oprava bugu: náhled nesmí přetékat přes text názvu
                    .background(theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(row.collides ? theme.danger : theme.border, lineWidth: 1)
                    )
                    .opacity(row.inRange ? 1 : 0.35)
                    .onPreferenceChange(AspectRatioKey.self) { aspect = $0 }
                HStack(spacing: 4) {
                    InOutButton(title: "I", active: isIn, action: onToggleIn)
                    InOutButton(title: "O", active: isOut, action: onToggleOut)
                }
                .padding(4)
            }
            .frame(width: width, height: height)
            .clipped()
            Text(row.proposedName)
                .font(.system(size: 10).monospaced())
                .foregroundStyle(row.collides ? theme.danger : (row.inRange ? theme.textPrimary : theme.textSecondary))
                .lineLimit(2)
                .frame(width: width, height: 26)
                .clipped()
        }
        .frame(width: width)
    }
}

/// Kulaté tlačítko In/Out na kartě v Export timeline.
struct InOutButton: View {
    @Environment(\.theme) private var theme
    let title: String
    let active: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: .bold).monospaced())
                .foregroundStyle(active ? theme.textInverted : theme.textPrimary)
                .frame(width: 20, height: 20)
                .background(Circle().fill(active ? theme.backgroundInverted : (hovering ? theme.surface : theme.background)))
                .overlay(Circle().stroke(theme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .scaleEffect(hovering ? 1.1 : 1)
        .animation(.easeInOut(duration: 0.15), value: hovering)
        .onHover { hovering = $0 }
        .pointingHand()
    }
}
