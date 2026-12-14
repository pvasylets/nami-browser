import SwiftUI
import WebKit

enum Destination {
  static func resolve(_ input: String, engine: String) -> URL? {
    let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty else { return nil }
    let domain = value.components(separatedBy: "/")[0]
    let explicit = ["https://", "http://"].contains { value.lowercased().hasPrefix($0) }
    if explicit
      || (!domain.contains(" ")
        && (domain.contains(".") || domain.components(separatedBy: ":").first == "localhost")),
      let url = URL(string: explicit ? value : "https://" + value), let host = url.host,
      !host.isEmpty
    {
      return url
    }
    var parts = URLComponents(
      string: engine == "Google" ? "https://www.google.com/search" : "https://duckduckgo.com/")
    parts?.queryItems = [URLQueryItem(name: "q", value: value)]
    let query = parts?.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
    parts?.percentEncodedQuery = query
    return parts?.url
  }
}

@MainActor
final class Tab: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate, Identifiable {
  let id = UUID()
  let web: WKWebView
  @Published var home = true
  @Published var error: String?
  var openTab: ((URLRequest) -> Void)?
  var record: ((String, String) -> Void)?
  var observations = [NSKeyValueObservation]()
  var title: String { home ? "New Tab" : web.title ?? web.url?.host ?? "Loading…" }
  var address: String { home ? "" : web.url?.absoluteString ?? "" }
  override init() {
    web = WKWebView()
    super.init()
    web.navigationDelegate = self
    web.uiDelegate = self
    web.allowsBackForwardNavigationGestures = true
    observe(\.url)
    observe(\.title)
    observe(\.estimatedProgress)
    observe(\.canGoBack)
    observe(\.canGoForward)
    observe(\.isLoading)
  }
  func observe<T>(_ key: KeyPath<WKWebView, T>) {
    observations.append(
      web.observe(key, options: [.new]) { [weak self] _, _ in
        DispatchQueue.main.async { self?.objectWillChange.send() }
      })
  }
  func load(_ request: URLRequest) {
    home = false
    error = nil
    web.load(request)
  }
  func back() {
    guard !home else { return }
    if error != nil {
      error = nil
      home = web.url == nil
      return
    }
    if web.canGoBack {
      web.goBack()
    } else {
      web.stopLoading()
      home = true
    }
  }
  func webView(
    _ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
    for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures
  ) -> WKWebView? {
    if let scheme = navigationAction.request.url?.scheme, ["https", "http"].contains(scheme) {
      openTab?(navigationAction.request)
    }
    return nil
  }
  func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
    error = nil
  }
  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    if !address.isEmpty { record?(address, title) }
  }
  func webView(
    _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
    withError failure: Error
  ) {
    if (failure as NSError).code != NSURLErrorCancelled { error = failure.localizedDescription }
  }
  func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError failure: Error) {
    self.webView(webView, didFailProvisionalNavigation: navigation, withError: failure)
  }
  func webView(
    _ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
    initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void
  ) {
    let panel = NSOpenPanel()
    panel.allowsMultipleSelection = parameters.allowsMultipleSelection
    panel.begin { response in completionHandler(response == .OK ? panel.urls : nil) }
  }
}

struct Page: NSViewRepresentable {
  let tab: Tab
  func makeNSView(context: Context) -> WKWebView { tab.web }
  func updateNSView(_ view: WKWebView, context: Context) {}
}
struct LinkItem: Codable, Identifiable {
  let url: String
  let name: String
  var id: String { url }
}
@MainActor final class Browser: ObservableObject {
  @Published var tabs = [Tab]()
  @Published var selected: Tab
  @Published var history = [LinkItem]()
  @Published var stars: [LinkItem] =
    (try? JSONDecoder().decode(
      [LinkItem].self, from: UserDefaults.standard.data(forKey: "stars") ?? Data())) ?? []
  {
    didSet { UserDefaults.standard.set(try? JSONEncoder().encode(stars), forKey: "stars") }
  }
  init() {
    selected = Tab()
    attach(selected)
  }
  func attach(_ tab: Tab) {
    tab.openTab = { [weak self] request in self?.newTab(request) }
    tab.record = { [weak self] url, name in
      guard let self else { return }
      history.removeAll { $0.url == url }
      history.insert(LinkItem(url: url, name: name), at: 0)
      if history.count > 100 { history.removeLast() }
    }
    tabs.append(tab)
  }
  func newTab(_ request: URLRequest? = nil) {
    let t = Tab()
    attach(t)
    selected = t
    if let request { t.load(request) }
  }
  func close(_ tab: Tab) {
    guard let index = tabs.firstIndex(of: tab) else { return }
    tab.web.stopLoading()
    tabs.remove(at: index)
    if tabs.isEmpty {
      newTab()
    } else if tab == selected {
      selected = tabs[min(index, tabs.count - 1)]
    }
  }
  func cycle(_ delta: Int) {
    if let i = tabs.firstIndex(of: selected) {
      selected = tabs[(i + delta + tabs.count) % tabs.count]
    }
  }
  func bookmark() {
    let url = selected.address
    guard !url.isEmpty else { return }
    if stars.contains(where: { $0.url == url }) {
      stars.removeAll { $0.url == url }
    } else {
      stars.insert(LinkItem(url: url, name: selected.title), at: 0)
    }
  }
}
