I asked GPT-6.3 Astra

> "Create the most beautiful web browser."

![Nami start page with a single search field framed by translucent blue waves](docs/nami.png)

# Nami

A native macOS browser written in Swift. SwiftUI draws the interface and the system WebKit framework renders websites. The project has no third-party dependencies.

Open a new tab and type an address or search query. Choose Google or DuckDuckGo under the search field. The sidebar keeps tabs within reach and folds away when you want the whole window for a page.

## Build and run

On macOS 14 or later with Xcode 15.3 or newer, run the following from the repository root.

```sh
./script/build_and_run.sh
```

The script builds and launches `dist/Nami.app`. The app is signed locally for development. It has not been notarized by Apple.

## Keyboard shortcuts

| Action | Shortcut |
| --- | --- |
| Focus the address field | ⌘L |
| Open or close a tab | ⌘T / ⌘W |
| Switch tabs | Control-Tab / Control-Shift-Tab |
| Go back or forward | ⌘[ / ⌘] |
| Reload | ⌘R |
| Add or remove a bookmark | ⌘D |

## Data and limitations

Bookmarks and the search preference stay on the Mac. The history list holds up to 100 recent pages in memory until the app quits. WebKit stores cookies and website data separately. Clearing the history list leaves that data intact.

This is an early desktop browser. It does not include extension support, a download manager, or browser sync.
