# News Reader

A native iOS news app built on [NewsAPI](https://newsapi.org).
It's written in Swift with SwiftUI and the **VIPER** architecture.

## Features

1. List of news categories
2. News sources for a category
3. News articles for a source
4. Article detail in a web view, with a progress bar, share button and "Open in Safari"
5. Search for news sources and for news articles
6. Endless scrolling on the sources and articles screens
7. A dedicated screen for every positive and negative case (see below)

## Requirements

- Xcode 16 or later (built and tested with Xcode 27.2)
- iOS 17.0 or later (iPhone and iPad)
- No third-party dependencies

## Getting started

1. Get a free API key at https://newsapi.org/register.
2. Create the secrets file and paste your key:
   ```sh
   cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig
   # then edit Config/Secrets.xcconfig:
   # NEWS_API_KEY = <your key>
   ```
   `Config/Secrets.xcconfig` is git-ignored, so the key never reaches the repository.
3. Open `NewsReader.xcodeproj`.
4. **On a real iPhone:** select the `NewsReader` target, open *Signing & Capabilities*, and pick your Team.
   If the bundle identifier is taken, change `BUNDLE_ID_PREFIX` in `Config/App.xcconfig`.
5. Run with ⌘R. Run the unit tests with ⌘U.

Without a key, the app still runs. Categories don't need the network, and the other screens show a "Missing API Key" message instead of crashing.

The `.xcodeproj` is generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen).
It's committed, so XcodeGen isn't needed to build. To regenerate after adding files, run `xcodegen generate`.

## Architecture

```
View (SwiftUI) ──user intents──▶ Presenter (@Observable, @MainActor)
     ▲                                │            │
     └────── observes state ──────────┘            ├──▶ Interactor (Sendable, async/await)
                                                   │        └──▶ HTTPClient ──▶ NewsAPI
                                                   └──▶ Router ──▶ Navigator (NavigationStack path)
Entities: Decodable models · Module builder: wires the pieces together
```

```
NewsReader/
├── App/            Composition root (AppContainer) and the root NavigationStack
├── Core/
│   ├── Networking/ HTTPClient, endpoints, APIError, API configuration
│   ├── Pagination/ Paginator<Item> (endless scrolling), LoadState
│   ├── UI/         RemoteImage + ImagePipeline, state views
│   ├── Formatting/ Date, query and monogram helpers
│   └── Navigation/ Route, Navigator, URLOpening
├── Entities/       NewsCategory, NewsSource, Article
└── Modules/        CategoryList · SourceList · ArticleList · ArticleDetail
```

Each module contains the same five files:

| File | Role |
|---|---|
| `*Contract.swift` | Protocols for Interactor, Router and Presenter, plus the display-ready view models |
| `*Interactor.swift` | Data access and business rules |
| `*Presenter.swift` | Screen state, mapping entities to view models, handling user intents |
| `*Router.swift` | Navigation and external URLs, plus the `*Module.build(...)` assembly |
| `*View.swift` | SwiftUI view, generic over its `Presenting` protocol |

### Main decisions

- **SwiftUI + VIPER.** Views are generic over a presenter protocol (`SourceListView<P: SourceListPresenting>`), so they never depend on a concrete presenter. Routers push typed `Route` values onto a shared `Navigator` that drives `NavigationStack(path:)`. Navigation therefore stays out of views and can be checked in unit tests.
- **Swift 6 strict concurrency.** Presenters are `@MainActor @Observable`. Interactors and clients are `Sendable`, and the stateful ones are actors. The project builds with **zero warnings**.
- **Categories come from the app itself.** NewsAPI's category list is fixed and documented, so it's bundled in the app and doesn't use any of the daily request quota.
- **Searching sources:** `/top-headlines/sources` returns every source in one response with no paging. The interactor (an actor) downloads the list once, caches it, and then searches and pages it locally. Search results appear instantly and cost no extra quota. The search ignores case and accents and matches both name and description.
- **Searching articles:** the app searches on the server with `/everything?sources=…&q=…`. Typing is debounced for 500 ms to save quota.
- **Feed fallback:** NewsAPI doesn't index every source in `/everything`. Ars Technica, Recode and Wired DE, for example, return 0 results there. When the first page is empty, the interactor switches to `/top-headlines?sources=…` and keeps using it for later pages of that query.
- **One `Paginator<Item>`** handles every endless list. It:
  - prefetches before the user reaches the end of the list
  - allows only one request in flight at a time
  - drops responses from a reload that has since been replaced
  - removes duplicate items by `id`
  - keeps current items visible during pull-to-refresh
  - shows an inline retry when loading the next page fails
  - moves on to the next page when a page adds no new items, so scrolling doesn't get stuck
- **Plan limits are expected.** The free plan caps results at 100 and returns `maximumResultsReached`. The app treats that as the end of the list instead of an error.
- **Article clean-up.** Articles marked `[Removed]` and links that aren't web links are filtered out. Author fields that contain a URL are hidden. `http` URLs are upgraded to `https` for App Transport Security.
- **Web view.** Links to `mailto:`, `tel:` and other apps open outside the app. Links that open a new window load in the same view. Harmless WebKit errors (cancelled navigations, frame loads handed to another handler) are ignored.
- **The API key is sent in a header.** It goes in `X-Api-Key`, so it never appears in URLs, logs or caches.

## Positive and negative cases

| Case | How it's handled |
|---|---|
| Normal data, more pages | Content plus endless scrolling |
| No search matches | `ContentUnavailableView.search` with the query |
| Category or source with no content | Message for that screen |
| Missing or invalid API key | Shows the problem; Retry is hidden because retrying can't succeed |
| Offline, timeout, server unreachable, 5xx | Full-screen error with Retry, or an inline Retry under a list |
| Rate limited (`rateLimited`, 429) | Its own message with Retry |
| Plan result limit (`maximumResultsReached`) | The list ends cleanly |
| Next page fails | Items already loaded stay; Retry appears in the list footer |
| Malformed JSON or a bad date | Reported as a decoding error; one bad date doesn't fail the whole page |
| Leaving a screen mid-request | Cancelled quietly and reloaded when the screen appears again |
| Web page fails to load | Error overlay with Retry and "Open in Safari" |

## Tests

- **Unit tests** (`NewsReader` scheme, ⌘U): 70 test cases with the Swift Testing framework. They cover:
  - the HTTP client and NewsAPI error codes
  - Paginator
  - local search and paging for sources
  - debounced search for articles
  - the `/top-headlines` fallback
  - article filtering
  - the web view state machine
  - every module's router

  They use mock interactors, mock routers and a `URLProtocol` stub, so they never touch the network. The suite passed 5 runs in a row with no flaky failures.
- **Live UI smoke test** (`NewsReaderUITests` scheme): an XCUITest walkthrough of every user story against the real NewsAPI, with a screenshot at each step. It needs a valid key and network access, so it's kept out of the default ⌘U run.

## Known NewsAPI limits (free Developer plan)

- 100 requests per day
- 100 results at most per query
- Articles are delayed by about 24 hours
- Some source data comes from NewsAPI's crawler as-is, such as placeholder titles for Ars Technica
