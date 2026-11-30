import SwiftUI

@main
struct NAMEApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let viewModel = AppViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: viewModel, appDelegate: appDelegate)
        }
        .defaultSize(width: 980, height: 660)
        .commands {
            // §4: Cmd+1/2/3 přepínají obrazovky Import / Timeline / Export
            CommandMenu(L("menu.screen")) {
                Button(L("screen.import")) {
                    viewModel.screen = .importPhotos
                }
                .keyboardShortcut("1", modifiers: .command)
                Button(L("screen.timeline")) {
                    viewModel.screen = .timeline
                }
                .keyboardShortcut("2", modifiers: .command)
                Button(L("screen.export")) {
                    viewModel.screen = .export
                }
                .keyboardShortcut("3", modifiers: .command)
            }
            // Zoom timeline a fotek (libovolné zvětšení/zmenšení)
            CommandMenu(L("menu.zoom")) {
                Button(L("zoom.in")) {
                    viewModel.thumbnailScale = min(viewModel.thumbnailScale + 0.25, 2.5)
                }
                .keyboardShortcut("=", modifiers: .command)
                Button(L("zoom.out")) {
                    viewModel.thumbnailScale = max(viewModel.thumbnailScale - 0.25, 0.5)
                }
                .keyboardShortcut("-", modifiers: .command)
            }
        }
    }
}
