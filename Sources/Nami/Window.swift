import SwiftUI
import WebKit

struct TabRow: View {
  @ObservedObject var item: Tab
  @ObservedObject var browser: Browser
  var body: some View {
    HStack {
      Button {
        browser.selected = item
      } label: {
        Label(item.title, systemImage: item.home ? "water.waves" : "globe").lineLimit(1).frame(
          maxWidth: .infinity, alignment: .leading
        ).contentShape(Rectangle())
      }
      Button {
        browser.close(item)
      } label: {
        Image(systemName: "xmark").font(.caption)
      }.help("Close Tab")
    }.padding(10).background(
      Color.accentColor.opacity(browser.selected == item ? 0.18 : 0),
      in: RoundedRectangle(cornerRadius: 10))
  }
}
struct BrowserView: View {
  @ObservedObject var browser: Browser
  @ObservedObject var tab: Tab
  @State private var sidebar = false
  @State private var input = ""
  @State private var panel = ""
  @State private var settings = false
  @FocusState private var focused: Bool
  @AppStorage("engine") var engine = "Google"
  let ink = Color(red: 0.035, green: 0.14, blue: 0.27)
  func go(_ value: String) {
    guard let url = Destination.resolve(value, engine: engine) else { return }
    focused = false
    panel = ""
    input = url.absoluteString
    tab.load(URLRequest(url: url))
  }
  var body: some View {
    ZStack {
      if tab.home {
        GeometryReader { geo in
          Image(nsImage: NSImage(named: "Surf") ?? NSImage()).resizable().scaledToFill().frame(
            width: geo.size.width, height: geo.size.height
          ).clipped()
        }
      }
      VStack(spacing: 0) {
        toolbar
        HStack(spacing: 0) {
          if sidebar {
            VStack(alignment: .leading, spacing: 10) {
              Button {
                browser.newTab()
              } label: {
                Label("New Tab", systemImage: "plus").padding(10)
              }
              Divider()
              ScrollViewReader { proxy in
                ScrollView {
                  VStack {
                    ForEach(browser.tabs) { t in TabRow(item: t, browser: browser).id(t.id) }
                  }
                }
                .onChange(of: tab.id, initial: true) { _, id in proxy.scrollTo(id) }
              }
            }.padding(10).frame(width: 216).background(
              .regularMaterial, in: RoundedRectangle(cornerRadius: 18)
            ).padding(8)
          }
          if tab.home {
            start
          } else if let error = tab.error {
            ContentUnavailableView {
              Label("Unable to load page", systemImage: "globe")
            } description: {
              Text(error)
            } actions: {
              Button("Edit address") { focused = true }.buttonStyle(.bordered)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
          } else {
            Page(tab: tab).id(tab.id).overlay(alignment: .top) {
              if tab.web.isLoading { ProgressView(value: tab.web.estimatedProgress) }
            }
          }
        }
      }
    }.buttonStyle(.plain).ignoresSafeArea(.container, edges: .top)
      .preferredColorScheme(tab.home ? .light : nil)
      .onChange(of: tab.id) { _, _ in
        focused = false
        input = tab.address
      }
      .onChange(of: tab.address) { _, url in if !focused { input = url } }
      .onReceive(NotificationCenter.default.publisher(for: .focusBar)) { _ in
        focused = true
        DispatchQueue.main.async {
          NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: nil)
        }
      }
  }
  func tool(_ symbol: String, _ title: String, _ action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Image(systemName: symbol).font(.system(size: 16, weight: .medium)).frame(
        width: 32, height: 32
      ).contentShape(Rectangle())
    }.help(title).accessibilityLabel(title)
  }
  var toolbar: some View {
    HStack(spacing: 6) {
      tool("sidebar.left", "Toggle tabs") {
        withAnimation(.easeOut(duration: 0.18)) { sidebar.toggle() }
      }
      Divider().frame(height: 18).padding(.horizontal, 4)
      tool("chevron.left", "Back") { tab.back() }.disabled(tab.home)
      tool("chevron.right", "Forward") {
        if tab.home { tab.home = false } else { tab.web.goForward() }
      }.disabled(tab.home ? tab.web.url == nil : !tab.web.canGoForward)
      if tab.home {
        Spacer()
      } else {
        tool(tab.web.isLoading ? "xmark" : "arrow.clockwise", "Reload or stop") {
          if tab.web.isLoading { tab.web.stopLoading() } else { tab.web.reload() }
        }
        tool("house", "Start page") {
          tab.web.stopLoading()
          tab.home = true
        }
        HStack {
          Image(systemName: tab.address.hasPrefix("https://") ? "lock" : "globe").foregroundStyle(
            .secondary)
          field
          tool(
            browser.stars.contains(where: { $0.url == tab.address }) ? "star.fill" : "star",
            "Toggle bookmark"
          ) { browser.bookmark() }
        }.padding(.leading, 14).padding(.trailing, 4).frame(height: 35).background(
          .primary.opacity(0.06), in: Capsule())
      }
      tool("plus", "New Tab") { browser.newTab() }
      Menu {
        ForEach(browser.tabs) { t in Button(t.title) { browser.selected = t } }
      } label: {
        Image(systemName: "square.on.square").frame(width: 30, height: 30)
      }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("All tabs")
      Menu {
        Button("Bookmarks") { panel = "Bookmarks" }
        Button("History") { panel = "History" }
        Divider()
        Button("Zoom In") { tab.web.pageZoom = min(3, tab.web.pageZoom + 0.1) }.keyboardShortcut(
          "=")
        Button("Actual Size") { tab.web.pageZoom = 1 }.keyboardShortcut("0")
        Button("Zoom Out") { tab.web.pageZoom = max(0.5, tab.web.pageZoom - 0.1) }.keyboardShortcut(
          "-")
        Divider()
        Picker("Search engine", selection: $engine) {
          Text("Google").tag("Google")
          Text("DuckDuckGo").tag("DuckDuckGo")
        }
      } label: {
        Image(systemName: "ellipsis").frame(width: 30, height: 30)
      }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
    }.font(.system(size: 15)).padding(.leading, 86).padding(.trailing, 16).frame(height: 54)
      .sheet(isPresented: Binding(get: { !panel.isEmpty }, set: { if !$0 { panel = "" } })) {
        library
      }
  }
  var field: some View {
    TextField("Search or enter an address", text: $input).textFieldStyle(.plain).focused($focused)
      .onSubmit { go(input) }.onExitCommand {
        focused = false
        input = tab.address
      }
  }
  var start: some View {
    GeometryReader { geo in
      VStack(spacing: 28) {
        HStack(spacing: 13) {
          Image(systemName: "water.waves").font(.system(size: 52, weight: .bold)).foregroundStyle(
            .linearGradient(
              colors: [.cyan, .blue, ink], startPoint: .topLeading, endPoint: .bottomTrailing))
          Text("Nami").font(.system(size: 68, weight: .semibold, design: .rounded)).tracking(-3)
        }
        HStack(spacing: 15) {
          Image(systemName: "magnifyingglass").font(.system(size: 20, weight: .medium))
          field.font(.system(size: 17))
          Button {
            go(input)
          } label: {
            Image(systemName: "arrow.right").font(.system(size: 17, weight: .semibold))
              .foregroundStyle(.white).frame(width: 38, height: 38).background(ink, in: Circle())
          }.help("Go")
        }.padding(.leading, 23).padding(.trailing, 12).frame(
          width: min(590, geo.size.width * 0.78), height: 62
        )
        .background(.white.opacity(0.84), in: Capsule()).overlay(
          Capsule().stroke(focused ? Color.blue : .white, lineWidth: 1.5)
        ).shadow(color: ink.opacity(0.14), radius: 20, y: 8)
        HStack(spacing: 26) {
          Button {
            panel = "Bookmarks"
          } label: {
            Label("Bookmarks", systemImage: "bookmark")
          }
          Button {
            panel = "History"
          } label: {
            Label("History", systemImage: "clock.arrow.circlepath")
          }
          Button {
            settings.toggle()
          } label: {
            Label(engine, systemImage: "magnifyingglass.circle")
          }.popover(isPresented: $settings) {
            Picker("Search engine", selection: $engine) {
              Text("Google").tag("Google")
              Text("DuckDuckGo").tag("DuckDuckGo")
            }.pickerStyle(.radioGroup).padding(20)
          }
        }.font(.system(size: 13, weight: .medium))
      }.foregroundStyle(ink).position(x: geo.size.width / 2, y: geo.size.height * 0.40)
    }
  }
  var library: some View {
    let saved = panel == "Bookmarks"
    let rows = saved ? browser.stars : browser.history
    return VStack {
      HStack {
        Text(panel).font(.title2.bold())
        Spacer()
        if !saved && !rows.isEmpty { Button("Clear") { browser.history = [] } }
        Button("Done") { panel = "" }.keyboardShortcut(.cancelAction)
      }
      if rows.isEmpty {
        ContentUnavailableView(
          saved ? "No bookmarks yet" : "No recent pages", systemImage: saved ? "bookmark" : "clock",
          description: Text(
            saved ? "Press ⌘D to save a page." : "Pages visited in this session appear here."))
      } else {
        List(rows) { item in
          HStack {
            Button {
              go(item.url)
            } label: {
              VStack(alignment: .leading) {
                Text(item.name)
                Text(item.url).font(.caption).foregroundStyle(.secondary)
              }.lineLimit(1)
            }.buttonStyle(.plain)
            Spacer()
            Button {
              if saved {
                browser.stars.removeAll { $0.id == item.id }
              } else {
                browser.history.removeAll { $0.id == item.id }
              }
            } label: {
              Image(systemName: "trash")
            }.buttonStyle(.plain)
          }
        }
      }
    }.padding(20).frame(width: 480, height: 360)
  }
}
