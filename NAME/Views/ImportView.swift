import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// První okno aplikace: Import — vkládání fotek, výběr (klik / více výběr) a barevné značení.
/// Dva režimy zobrazení: klasická mřížka, nebo nekonečná plocha (volné umisťování tažením).
enum ImportMode: Hashable {
    case grid
    case canvas
}

struct ImportView: View {
    @ObservedObject var vm: AppViewModel
    @Environment(\.theme) private var theme
    @State private var mode: ImportMode = .grid
    @State private var isFileDragOver = false

    var body: some View {
        FileDropContainer(isTargeted: $isFileDragOver, onFiles: { urls in vm.add(urls: urls) }) {
            VStack(spacing: 0) {
                header
                if !vm.selection.isEmpty {
                    selectionToolbar
                }
                ZStack {
                    if vm.items.isEmpty {
                        emptyState
                    } else if mode == .grid {
                        grid
                    } else {
                        canvas
                    }
                    if isFileDragOver {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(theme.border, style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                            .padding(12)
                            .animation(.easeInOut(duration: 0.15), value: isFileDragOver)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text(photoCountText(vm.items.count))
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(theme.textPrimary)
            Spacer()
            AppSegmentedControl(selection: $mode, options: [
                (.grid, L("import.grid")),
                (.canvas, L("import.canvas")),
            ])
            Button(L("timeline.add")) {
                pickFiles()
            }
            .buttonStyle(BorderedButtonStyle())
        }
        .padding(.horizontal, 24)
        .padding(.top, 24)
        .padding(.bottom, 12)
    }

    /// Lišta nad výběrem: přiřazení barevné značky vybraným fotkám.
    private var selectionToolbar: some View {
        HStack(spacing: 10) {
            Text(String(format: L("import.selected"), vm.selection.count))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(theme.textPrimary)
            Text(L("import.assignMark"))
                .font(.system(size: 12))
                .foregroundStyle(theme.textSecondary)
            ForEach(MarkColor.allCases, id: \.self) { mark in
                Button {
                    vm.setMark(mark, for: vm.selection)
                } label: {
                    Circle()
                        .fill(mark.color)
                        .frame(width: 18, height: 18)
                        .overlay(Circle().stroke(theme.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help(mark.label)
                .pointingHand()
            }
            Button(L("import.clearSelection")) {
                vm.clearSelection()
            }
            .buttonStyle(BorderedButtonStyle())
            Spacer()
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 8)
        .background(theme.surface)
        .overlay(Rectangle().fill(theme.border).frame(height: 1), alignment: .bottom)
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Spacer()
            VStack(spacing: 16) {
                Text(L("timeline.empty"))
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(theme.textSecondary)
                Button(L("timeline.add")) {
                    pickFiles()
                }
                .buttonStyle(PrimaryButtonStyle())
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .dashedBorder(theme.border, cornerRadius: 8)
            .padding(48)
            Spacer()
        }
    }

    /// Klasické zobrazení: mřížka miniatur, klik = výběr.
    private var grid: some View {
        ScrollView(.vertical, showsIndicators: true) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 12)], spacing: 12) {
                ForEach(vm.items) { item in
                    ImportCard(item: item, selected: vm.selection.contains(item.id)) {
                        vm.toggleSelect(item.id)
                    }
                }
            }
            .padding(24)
        }
    }

    /// Nekonečná plocha: fotky lze libovolně přetahovat a porovnávat v prostoru.
    private var canvas: some View {
        ScrollView([.horizontal, .vertical], showsIndicators: true) {
            ZStack(alignment: .topLeading) {
                Rectangle()
                    .fill(theme.surface)
                    .frame(width: 4000, height: 2600)
                ForEach(Array(vm.items.enumerated()), id: \.element.id) { index, item in
                    CanvasCard(vm: vm, item: item, index: index)
                }
            }
            .frame(width: 4000, height: 2600)
        }
    }

    private func pickFiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = UTType.supportedImageTypes
        panel.prompt = L("timeline.add")
        if panel.runModal() == .OK {
            vm.add(urls: panel.urls)
        }
    }
}

/// Karta ve výchozí mřížce na Importu: čára značky nahoře, miniatura, název, překryv výběru.
struct ImportCard: View {
    @Environment(\.theme) private var theme
    let item: PhotoItem
    let selected: Bool
    let onTap: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(item.mark.color)
                .frame(height: 5)
            ZStack(alignment: .topLeading) {
                ThumbnailView(url: item.url, height: 110)
                    .frame(width: 170, height: 110)
                    .clipped()
                    .background(theme.surface)
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(theme.backgroundInverted)
                        .padding(6)
                }
            }
            .overlay(
                Rectangle()
                    .stroke(selected ? theme.backgroundInverted : theme.border, lineWidth: selected ? 3 : 1)
            )
            Text(item.fileName)
                .font(.system(size: 11).monospaced())
                .foregroundStyle(theme.textPrimary)
                .lineLimit(1)
                .frame(width: 170)
                .clipped()
                .padding(.vertical, 4)
        }
        .frame(width: 170)
        .contentShape(Rectangle())
        .onTapGesture { onTap() }
        .pointingHand()
    }
}

/// Karta na nekonečné ploše: volně přetahovatelná (pozice se ukládá do položky v rámci relace).
struct CanvasCard: View {
    @Environment(\.theme) private var theme
    @ObservedObject var vm: AppViewModel
    let item: PhotoItem
    let index: Int
    @State private var dragOffset: CGSize = .zero

    var body: some View {
        let base = vm.canvasPosition(for: item, index: index)
        let selected = vm.selection.contains(item.id)
        VStack(spacing: 0) {
            Rectangle()
                .fill(item.mark.color)
                .frame(height: 5)
            ZStack(alignment: .topLeading) {
                ThumbnailView(url: item.url, height: 90)
                    .frame(width: 150, height: 90)
                    .clipped()
                    .background(theme.surface)
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(theme.backgroundInverted)
                        .padding(5)
                }
            }
            .overlay(
                Rectangle()
                    .stroke(selected ? theme.backgroundInverted : theme.border, lineWidth: selected ? 3 : 1)
            )
            Text(item.fileName)
                .font(.system(size: 10).monospaced())
                .foregroundStyle(theme.textPrimary)
                .lineLimit(1)
                .frame(width: 150)
                .clipped()
                .padding(.vertical, 3)
        }
        .frame(width: 150)
        .background(theme.background)
        .position(x: base.x + dragOffset.width, y: base.y + dragOffset.height)
        .gesture(
            DragGesture()
                .onChanged { dragOffset = $0.translation }
                .onEnded { value in
                    vm.setCanvasPos(item.id, CGPoint(x: base.x + value.translation.width, y: base.y + value.translation.height))
                    dragOffset = .zero
                }
        )
        .onTapGesture { vm.toggleSelect(item.id) }
        .pointingHand()
    }
}
