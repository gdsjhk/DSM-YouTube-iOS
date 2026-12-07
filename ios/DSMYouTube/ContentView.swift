import SwiftUI

struct ContentView: View {
    @StateObject private var webController = WebViewController()
    @StateObject private var voiceManager = VoiceSearchManager()

    @AppStorage("bg_play_enabled") private var bgPlayEnabled: Bool = true
    @State private var selectedTab: DSMTab = .home
    @State private var isSearchOpen: Bool = false
    @State private var searchText: String = ""
    @FocusState private var isSearchFocused: Bool

    @State private var toastMessage: String?
    @State private var updateInfo: AppUpdateInfo?

    var body: some View {
        ZStack {
            DSMColor.black.ignoresSafeArea()

            VStack(spacing: 0) {
                // Top Bar or Inline Search Bar
                if isSearchOpen {
                    searchBarView
                } else {
                    topBarView
                }

                // Thin YouTube Red Progress Bar
                if webController.isLoading && webController.progress < 1.0 {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            DSMColor.black
                            DSMColor.red
                                .frame(width: geo.size.width * CGFloat(max(0.05, webController.progress)))
                        }
                    }
                    .frame(height: 2)
                }

                // Main YouTube Ad-Free WebView
                YouTubeWebView(
                    controller: webController,
                    initialURL: DSMTab.home.fallbackURL,
                    backgroundPlayEnabled: bgPlayEnabled
                )
                .ignoresSafeArea(.keyboard, edges: .bottom)

                // Bottom Navigation Bar
                bottomNavBar
            }

            // Voice Search Overlay
            if voiceManager.isListening {
                voiceOverlay
            }

            // Toast Notification
            if let message = toastMessage {
                VStack {
                    Spacer()
                    Text(message)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(DSMColor.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(DSMColor.surfaceElevated.opacity(0.95))
                        .cornerRadius(20)
                        .padding(.bottom, 74)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
                .allowsHitTesting(false)
            }
        }
        .onAppear {
            webController.onOpenSearchRequested = {
                openSearch()
            }
            webController.onVoiceSearchRequested = {
                startVoiceSearch()
            }
            AppUpdateManager.checkForUpdate { info in
                if let info = info {
                    self.updateInfo = info
                }
            }
        }
        .onChange(of: voiceManager.errorMessage) { newError in
            if let err = newError {
                showToast(err)
            }
        }
        .sheet(item: $updateInfo) { info in
            updateSheet(info: info)
        }
    }

    // MARK: - Top App Bar
    private var topBarView: some View {
        HStack(spacing: 6) {
            if webController.canGoBack {
                Button(action: { webController.goBack() }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(DSMColor.white)
                        .frame(width: 28, height: 34)
                }
            }

            Image("AppLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 26, height: 26)
                .cornerRadius(6)

            Text("DSM YouTube")
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(DSMColor.white)
                .lineLimit(1)

            Text("Ad-Free")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(DSMColor.greenText)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(DSMColor.greenBadge)
                .cornerRadius(4)

            Spacer(minLength: 4)

            // Background Play Toggle
            Button(action: {
                bgPlayEnabled.toggle()
                webController.setBackgroundPlayEnabled(bgPlayEnabled)
                showToast(bgPlayEnabled ? "Background Play: ON" : "Background Play: OFF")
            }) {
                Image(systemName: bgPlayEnabled ? "headphones.circle.fill" : "headphones")
                    .font(.system(size: 18))
                    .foregroundColor(bgPlayEnabled ? DSMColor.greenText : DSMColor.gray)
                    .frame(width: 34, height: 34)
            }

            // Picture-in-Picture
            Button(action: {
                webController.triggerPiP { ok in
                    if !ok {
                        showToast("សូមចាក់វីដេអូជាមុនសិន ដើម្បីប្រើ Picture-in-Picture")
                    }
                }
            }) {
                Image(systemName: "pip.enter")
                    .font(.system(size: 17))
                    .foregroundColor(DSMColor.white)
                    .frame(width: 34, height: 34)
            }

            // Search
            Button(action: { openSearch() }) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 17))
                    .foregroundColor(DSMColor.white)
                    .frame(width: 34, height: 34)
            }

            // Voice Search
            Button(action: { startVoiceSearch() }) {
                Image(systemName: "mic.fill")
                    .font(.system(size: 17))
                    .foregroundColor(DSMColor.white)
                    .frame(width: 34, height: 34)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 50)
        .background(DSMColor.black)
    }

    // MARK: - Inline Search Bar
    private var searchBarView: some View {
        HStack(spacing: 8) {
            TextField("Search YouTube", text: $searchText)
                .focused($isSearchFocused)
                .submitLabel(.search)
                .onSubmit {
                    performSearch()
                }
                .foregroundColor(DSMColor.white)
                .padding(.horizontal, 14)
                .frame(height: 38)
                .background(DSMColor.surfaceElevated)
                .cornerRadius(19)

            Button(action: { performSearch() }) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 17))
                    .foregroundColor(DSMColor.white)
                    .frame(width: 34, height: 34)
            }

            Button(action: { startVoiceSearch() }) {
                Image(systemName: "mic.fill")
                    .font(.system(size: 17))
                    .foregroundColor(DSMColor.white)
                    .frame(width: 34, height: 34)
            }

            Button("Cancel") {
                isSearchFocused = false
                isSearchOpen = false
                searchText = ""
            }
            .font(.system(size: 14))
            .foregroundColor(DSMColor.gray)
        }
        .padding(.horizontal, 12)
        .frame(height: 50)
        .background(DSMColor.black)
    }

    // MARK: - Bottom Navigation Bar
    private var bottomNavBar: some View {
        VStack(spacing: 0) {
            Divider().background(DSMColor.divider)
            HStack(spacing: 0) {
                ForEach(DSMTab.allCases, id: \.self) { tab in
                    Button(action: {
                        selectedTab = tab
                        webController.navigateTab(tab)
                    }) {
                        VStack(spacing: 4) {
                            Image(systemName: tab.systemIcon)
                                .font(.system(size: 19))
                            Text(tab.title)
                                .font(.system(size: 10, weight: .medium))
                        }
                        .foregroundColor(selectedTab == tab ? DSMColor.white : DSMColor.gray)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                    }
                }
            }
            .background(DSMColor.black)
        }
    }

    // MARK: - Voice Listening Overlay
    private var voiceOverlay: some View {
        ZStack {
            Color.black.opacity(0.75).ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: "mic.circle.fill")
                    .font(.system(size: 64))
                    .foregroundColor(DSMColor.red)

                Text(voiceManager.recognizedText.isEmpty ? "និយាយដើម្បីស្វែងរក (ខ្មែរ / English)..." : voiceManager.recognizedText)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(DSMColor.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                HStack(spacing: 16) {
                    Button("បោះបង់") {
                        voiceManager.stop()
                    }
                    .foregroundColor(DSMColor.gray)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(DSMColor.surfaceElevated)
                    .cornerRadius(20)

                    if !voiceManager.recognizedText.isEmpty {
                        Button("ស្វែងរក") {
                            let query = voiceManager.recognizedText
                            voiceManager.stop()
                            webController.search(query: query)
                            isSearchOpen = false
                        }
                        .foregroundColor(DSMColor.white)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 10)
                        .background(DSMColor.red)
                        .cornerRadius(20)
                    }
                }
            }
            .padding(28)
            .background(DSMColor.surface)
            .cornerRadius(20)
            .padding(.horizontal, 28)
        }
    }

    // MARK: - Update Required Sheet
    private func updateSheet(info: AppUpdateInfo) -> some View {
        VStack(spacing: 18) {
            Image("AppLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 64, height: 64)
                .cornerRadius(14)

            Text("មានកំណែថ្មី (Update Available)")
                .font(.system(size: 19, weight: .bold))
                .foregroundColor(DSMColor.white)

            Text("កម្មវិធីរបស់លោកអ្នក\nស្ថិតនៅក្នុង Version ចាស់\nសូមធ្វើបច្ចុប្បន្នភាព\nដើម្បីអាចប្រើប្រាស់បន្តបាន")
                .font(.system(size: 15))
                .foregroundColor(DSMColor.gray)
                .multilineTextAlignment(.center)

            VStack(spacing: 6) {
                Text("បច្ចុប្បន្ន៖ \(info.oldVersionLabel)")
                    .font(.system(size: 13))
                    .foregroundColor(DSMColor.gray)
                Text("កំណែថ្មី៖ \(info.newVersionLabel)")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(DSMColor.greenText)
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(DSMColor.surfaceElevated)
            .cornerRadius(10)

            HStack(spacing: 12) {
                Button("Cancel") {
                    updateInfo = nil
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(DSMColor.surfaceElevated)
                .foregroundColor(DSMColor.white)
                .cornerRadius(10)

                Button("Update Now") {
                    UIApplication.shared.open(info.downloadPageURL)
                    updateInfo = nil
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(DSMColor.red)
                .foregroundColor(DSMColor.white)
                .font(.system(size: 15, weight: .bold))
                .cornerRadius(10)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DSMColor.black.ignoresSafeArea())
    }

    // MARK: - Helpers
    private func openSearch() {
        isSearchOpen = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            isSearchFocused = true
        }
    }

    private func performSearch() {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        webController.search(query: query)
        isSearchFocused = false
        isSearchOpen = false
    }

    private func startVoiceSearch() {
        isSearchFocused = false
        voiceManager.requestAndStart { query in
            webController.search(query: query)
            isSearchOpen = false
        }
    }

    private func showToast(_ text: String) {
        withAnimation {
            toastMessage = text
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            withAnimation {
                if toastMessage == text {
                    toastMessage = nil
                }
            }
        }
    }
}
