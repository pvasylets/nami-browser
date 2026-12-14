import SwiftUI
import WebKit

@main struct NamiApp: App {
  @StateObject var browser = Browser()
  var body: some Scene {
    Window("Nami", id: "browser") {
      BrowserView(browser: browser, tab: browser.selected)
        .frame(minWidth: 800, minHeight: 580)
        .onAppear {
          NSApp.setActivationPolicy(.regular)
          NSApp.activate(ignoringOtherApps: true)
        }
    }.windowStyle(.hiddenTitleBar).defaultSize(width: 1240, height: 800)
      .commands {
        CommandGroup(replacing: .newItem) {
          Button("New Tab") { browser.newTab() }.keyboardShortcut("t")
          Button("Close Tab") { browser.close(browser.selected) }.keyboardShortcut("w")
        }
        CommandMenu("Browse") {
          Button("Open Location") { NotificationCenter.default.post(name: .focusBar, object: nil) }
            .keyboardShortcut("l")
          Button("Reload") { browser.selected.web.reload() }.keyboardShortcut("r")
          Button("Toggle Bookmark") { browser.bookmark() }.keyboardShortcut("d")
          Button("Next Tab") { browser.cycle(1) }.keyboardShortcut(.tab, modifiers: .control)
          Button("Previous Tab") { browser.cycle(-1) }.keyboardShortcut(
            .tab, modifiers: [.control, .shift])
          Button("Back") { browser.selected.back() }.keyboardShortcut("[")
          Button("Forward") {
            guard browser.selected.web.url != nil else { return }
            browser.selected.home = false
            browser.selected.web.goForward()
          }.keyboardShortcut("]")
        }
      }
  }
}
extension Notification.Name { static let focusBar = Notification.Name("focusBar") }
