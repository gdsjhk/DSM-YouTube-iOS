import Foundation
import WebKit

/// Multi-layer YouTube Ad-Blocker for iOS WKWebView:
/// 1. Native WKContentRuleList (network-level blocking of ad hosts & URLs)
/// 2. Injected CSS & JSON/fetch payload stripping + instant 0ms video ad skipper
/// 3. Background playback visibility spoofing so iOS keeps playing audio in background
enum YouTubeAdBlocker {

    /// WebKit Content Blocker JSON rules (compiled natively by WKContentRuleListStore)
    static let contentBlockerRulesJSON: String = """
    [
      {
        "trigger": {
          "url-filter": ".*(doubleclick\\\\.net|googlesyndication\\\\.com|googleadservices\\\\.com|adservice\\\\.google\\\\.|ad\\\\.youtube\\\\.com|ads\\\\.youtube\\\\.com|google-analytics\\\\.com|googletagmanager\\\\.com|imasdk\\\\.googleapis\\\\.com|2mdn\\\\.net|fwmrm\\\\.net|innovid\\\\.com|moatads\\\\.com).*"
        },
        "action": { "type": "block" }
      },
      {
        "trigger": {
          "url-filter": ".*(/pagead/|/api/stats/ads|/api/stats/atr|/ptracking|/get_midroll_info|/youtubei/v1/player/ad_break|googlevideo\\\\.com/videogoodput|/pcs/activeview).*"
        },
        "action": { "type": "block" }
      },
      {
        "trigger": {
          "url-filter": ".*googlevideo\\\\.com/videoplayback.*(ad_type=|adformat=|&oad=|&ctier=l).*"
        },
        "action": { "type": "block" }
      }
    ]
    """

    static func compileContentRuleList(completion: @escaping (WKContentRuleList?) -> Void) {
        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: "com.dsm.youtube.adblock.rules.v1",
            encodedContentRuleList: contentBlockerRulesJSON
        ) { ruleList, _ in
            DispatchQueue.main.async {
                completion(ruleList)
            }
        }
    }

    /// Background-play visibility spoof + YouTube Ad-Blocker + SPA Tab Navigation + Native Bridge
    static let adBlockJS: String = #"""
    (function() {
        const STYLE_ID = 'dsm-adblock-style';
        const CSS_RULES = `
            /* Block all YouTube mobile & desktop ad/sponsored/promo elements */
            ad-slot-renderer,
            ytm-ad-slot-renderer,
            ytm-in-feed-ad-layout-renderer,
            ytm-promoted-sparkles-web-renderer,
            ytm-promoted-sparkles-text-search-renderer,
            ytm-promoted-video-renderer,
            ytm-promoted-video-inline-renderer,
            ytm-companion-slot-renderer,
            ytm-mealbar-promo-renderer,
            ytm-statement-banner-renderer,
            ytm-app-promo-renderer,
            ytm-open-app-dialog-renderer,
            ytm-upsell-dialog-renderer,
            ytm-engagement-panel-section-list-renderer[target-id="engagement-panel-ads"],
            ytm-merch-shelf-renderer,
            ytm-product-carousel-renderer,
            ytm-video-with-context-renderer:has(ad-slot-renderer),
            ytm-video-with-context-renderer:has(ad-badge-view-model),
            ytm-video-with-context-renderer:has(.ad-badge),
            ytm-item-section-renderer:has(> ytm-ad-slot-renderer),
            ytm-item-section-renderer:has(> ad-slot-renderer),
            ytm-rich-item-renderer:has(ad-slot-renderer),
            ytm-rich-section-renderer:has(ad-slot-renderer),
            ad-badge-view-model,
            ad-avatar-lockup-view-model,
            .open-in-app-dialog,
            ytd-ad-slot-renderer,
            ytd-banner-promo-renderer,
            ytd-promoted-sparkles-web-renderer,
            ytd-display-ad-renderer,
            ytd-in-feed-ad-layout-renderer,
            #masthead-ad,
            #player-ads,
            .ytp-ad-module,
            .ytp-ad-overlay-container,
            .ytp-ad-progress-list,
            .ytp-ad-player-overlay,
            .ytp-ad-player-overlay-layout,
            .ytp-ad-action-interstitial,
            .ytp-ad-image-overlay,
            .ytp-ad-text-overlay,
            .ytp-ad-visit-advertiser-button,
            .ytp-ad-message-container,
            .ad-container,
            .ad-div,
            .video-ads,
            /* Hide duplicate mobile web top header and bottom nav bar */
            ytm-mobile-topbar-renderer:not([mode="searching"]):not([is-searching]),
            ytm-mobile-topbar-renderer:not([mode="searching"]):not([is-searching]) header.mobile-topbar-header,
            ytm-mobile-topbar-renderer:not([mode="searching"]):not([is-searching]) .mobile-topbar-header,
            ytm-mobile-topbar-renderer:not([mode="searching"]):not([is-searching]) #header-bar,
            .ytm-header-bar-placeholder,
            ytm-pivot-bar-renderer,
            ytm-bottom-nav-bar-renderer,
            .pivot-bar-renderer,
            button.ytp-unmute,
            .ytp-unmute {
                display: none !important;
                height: 0 !important;
                max-height: 0 !important;
                min-height: 0 !important;
                overflow: hidden !important;
                visibility: hidden !important;
            }
            ytm-app, body, #app {
                padding-top: 0 !important;
                padding-bottom: 0 !important;
            }
            ytm-feed-filter-chip-bar-renderer,
            .chip-bar-container,
            #player-container-id,
            .player-container,
            .sticky-player {
                top: 0 !important;
            }
            * {
                -webkit-tap-highlight-color: transparent !important;
            }
            html, body {
                background-color: #0F0F0F !important;
                overscroll-behavior-y: contain;
                -webkit-overflow-scrolling: touch;
            }
            button[aria-label="Explore"],
            a[aria-label="Explore"],
            ytm-chip-cloud-chip-renderer a[href*="/feed/explore"] {
                display: none !important;
            }
        `;

        function ensureStyle() {
            const parent = document.head || document.documentElement;
            if (!parent) return;
            if (!document.getElementById(STYLE_ID)) {
                const style = document.createElement('style');
                style.id = STYLE_ID;
                style.textContent = CSS_RULES;
                parent.appendChild(style);
            }
        }

        ensureStyle();

        if (window.__dsmAdBlockInstalled) return;
        window.__dsmAdBlockInstalled = true;
        window.__dsmBgPlayEnabled = true;

        // 1. Background playback support: prevent YouTube from pausing on visibilitychange when enabled
        try {
            Object.defineProperty(document, 'hidden', {
                get: function() { return window.__dsmBgPlayEnabled ? false : document.webkitHidden; },
                configurable: true
            });
            Object.defineProperty(document, 'visibilityState', {
                get: function() { return window.__dsmBgPlayEnabled ? 'visible' : 'hidden'; },
                configurable: true
            });
            document.addEventListener('visibilitychange', function(e) {
                if (window.__dsmBgPlayEnabled) {
                    e.stopImmediatePropagation();
                }
            }, true);
        } catch (e) {}

        // 2. Strip ad properties from SSR & fetched JSON payloads
        const AD_ITEM_KEYS = [
            'adSlotRenderer',
            'promotedSparklesWebRenderer',
            'promotedSparklesTextSearchRenderer',
            'promotedVideoRenderer',
            'inFeedAdLayoutRenderer',
            'bannerPromoRenderer',
            'statementBannerRenderer',
            'mealbarPromoRenderer',
            'adPlacementRenderer'
        ];

        function isAdObject(item) {
            if (!item || typeof item !== 'object') return false;
            for (let i = 0; i < AD_ITEM_KEYS.length; i++) {
                if (AD_ITEM_KEYS[i] in item) return true;
            }
            if (item.richItemRenderer && item.richItemRenderer.content && isAdObject(item.richItemRenderer.content)) {
                return true;
            }
            if (item.itemSectionRenderer && Array.isArray(item.itemSectionRenderer.contents) &&
                item.itemSectionRenderer.contents.length === 1 &&
                isAdObject(item.itemSectionRenderer.contents[0])) {
                return true;
            }
            return false;
        }

        function stripFeedArray(arr) {
            if (!Array.isArray(arr)) return;
            for (let i = arr.length - 1; i >= 0; i--) {
                const item = arr[i];
                if (isAdObject(item)) {
                    arr.splice(i, 1);
                } else if (item && typeof item === 'object') {
                    if (item.itemSectionRenderer && Array.isArray(item.itemSectionRenderer.contents)) {
                        stripFeedArray(item.itemSectionRenderer.contents);
                    }
                    if (item.richSectionRenderer && item.richSectionRenderer.content) {
                        if (isAdObject(item.richSectionRenderer.content)) arr.splice(i, 1);
                    }
                }
            }
        }

        function stripAds(obj) {
            if (!obj || typeof obj !== 'object') return obj;
            if (obj.adPlacements) obj.adPlacements = [];
            if (obj.playerAds) obj.playerAds = [];
            if (obj.adSlots) obj.adSlots = [];
            if (obj.adBreakHeartbeatParams) delete obj.adBreakHeartbeatParams;
            if (obj.adBreakParams) delete obj.adBreakParams;
            if (obj.playerResponse && typeof obj.playerResponse === 'object') {
                stripAds(obj.playerResponse);
            }
            try {
                const tabs = obj.contents && obj.contents.singleColumnBrowseResultsRenderer && obj.contents.singleColumnBrowseResultsRenderer.tabs;
                if (Array.isArray(tabs)) {
                    for (let i = 0; i < tabs.length; i++) {
                        const sec = tabs[i] && tabs[i].tabRenderer && tabs[i].tabRenderer.content;
                        if (sec && sec.richGridRenderer && Array.isArray(sec.richGridRenderer.contents)) {
                            stripFeedArray(sec.richGridRenderer.contents);
                        }
                        if (sec && sec.sectionListRenderer && Array.isArray(sec.sectionListRenderer.contents)) {
                            stripFeedArray(sec.sectionListRenderer.contents);
                        }
                    }
                }
                const searchSec = obj.contents && obj.contents.sectionListRenderer && obj.contents.sectionListRenderer.contents;
                if (Array.isArray(searchSec)) stripFeedArray(searchSec);

                const watchSec = obj.contents && obj.contents.singleColumnWatchNextResults &&
                    obj.contents.singleColumnWatchNextResults.results &&
                    obj.contents.singleColumnWatchNextResults.results.results &&
                    obj.contents.singleColumnWatchNextResults.results.results.contents;
                if (Array.isArray(watchSec)) stripFeedArray(watchSec);

                const contItems = obj.onResponseReceivedActions || obj.onResponseReceivedEndpoints || obj.onResponseReceivedCommands;
                if (Array.isArray(contItems)) {
                    for (let i = 0; i < contItems.length; i++) {
                        const act = contItems[i];
                        const append = act && (act.appendContinuationItemsAction || act.reloadContinuationItemsCommand);
                        if (append && Array.isArray(append.continuationItems)) {
                            stripFeedArray(append.continuationItems);
                        }
                    }
                }
            } catch (e) {}
            return obj;
        }

        try {
            if (window.ytInitialPlayerResponse) stripAds(window.ytInitialPlayerResponse);
            if (window.ytInitialData) stripAds(window.ytInitialData);
        } catch (e) {}

        const origParse = JSON.parse;
        JSON.parse = function(text, reviver) {
            const res = origParse.call(this, text, reviver);
            if (typeof text === 'string' && text.length > 200 &&
                (text.indexOf('adPlacements') !== -1 || text.indexOf('playerAds') !== -1 ||
                 text.indexOf('adSlots') !== -1 || text.indexOf('adSlotRenderer') !== -1 ||
                 text.indexOf('promoted') !== -1)) {
                try { return stripAds(res); } catch (e) { return res; }
            }
            return res;
        };

        if (window.Response && Response.prototype.json) {
            const origJson = Response.prototype.json;
            Response.prototype.json = function() {
                return origJson.call(this).then(stripAds);
            };
        }

        if (window.fetch) {
            const origFetch = window.fetch;
            window.fetch = function(input, init) {
                try {
                    const u = typeof input === 'string' ? input : (input && input.url ? input.url : '');
                    if (u && (u.indexOf('/youtubei/v1/player/ad_break') !== -1 ||
                              u.indexOf('/api/stats/ads') !== -1 ||
                              u.indexOf('/pagead/') !== -1 ||
                              u.indexOf('doubleclick.net') !== -1)) {
                        return Promise.resolve(new Response('{}', { status: 200, headers: { 'Content-Type': 'application/json' } }));
                    }
                } catch (e) {}
                return origFetch.apply(this, arguments);
            };
        }

        // 3. Instant video-ad skipper
        let wasSkippingAd = false;

        function checkAndSkipVideoAd(videoOverride) {
            const adShowing = document.querySelector(
                '.ad-showing, .ad-interrupting, .ytp-ad-player-overlay, .ytp-ad-player-overlay-layout, .ytp-ad-skip-button, .ytp-ad-skip-button-modern, .ytp-skip-ad-button'
            );
            if (adShowing) {
                wasSkippingAd = true;
                const skipSelectors = [
                    '.ytp-ad-skip-button',
                    '.ytp-ad-skip-button-modern',
                    '.ytp-skip-ad-button',
                    '.ytp-ad-skip-button-slot button',
                    'button[id^="skip-button"]',
                    '.ytp-ad-overlay-close-button'
                ];
                for (let i = 0; i < skipSelectors.length; i++) {
                    const btn = document.querySelector(skipSelectors[i]);
                    if (btn) { try { btn.click(); } catch (e) {} }
                }
                const video = videoOverride || document.querySelector('#movie_player video, ytm-player video, video');
                if (video) {
                    video.muted = true;
                    if (isFinite(video.duration) && video.duration > 0) {
                        try { video.currentTime = video.duration; } catch (e) {}
                    }
                    try { video.playbackRate = 16.0; } catch (e) {}
                }
                return true;
            } else if (wasSkippingAd) {
                wasSkippingAd = false;
                const video = videoOverride || document.querySelector('#movie_player video, ytm-player video');
                if (video) {
                    try { video.playbackRate = 1.0; } catch (e) {}
                    try {
                        video.muted = false;
                        if (video.volume === 0) video.volume = 1.0;
                    } catch (e) {}
                }
            }
            return false;
        }

        let running = false;
        let scheduled = false;

        function setDisplay(el, value) {
            if (el && el.style.getPropertyValue('display') !== value) {
                el.style.setProperty('display', value, 'important');
            }
        }

        function handleAds() {
            if (running) return;
            running = true;
            try {
                ensureStyle();
                const topbar = document.querySelector('ytm-mobile-topbar-renderer, header.mobile-topbar-header');
                if (topbar) {
                    setDisplay(topbar, 'none');
                }

                if (!checkAndSkipVideoAd(null) && (window.location.pathname === '/watch' || window.location.pathname.startsWith('/shorts/'))) {
                    const watchVideo = document.querySelector('#movie_player video, ytm-player video, #player-container-id video');
                    if (watchVideo) {
                        watchVideo.setAttribute('playsinline', '');
                        watchVideo.setAttribute('webkit-playsinline', '');
                        if (watchVideo.muted) {
                            watchVideo.muted = false;
                            if (watchVideo.volume === 0) watchVideo.volume = 1.0;
                        }
                    }
                }

                // Dismiss "Watch in YouTube app" / "Open App" popups
                const dialogs = document.querySelectorAll('tp-yt-paper-dialog, ytm-bottom-sheet-renderer, ytm-upsell-dialog-renderer, ytm-open-app-dialog-renderer, ytm-app-promo-renderer');
                for (let i = 0; i < dialogs.length; i++) {
                    const dlg = dialogs[i];
                    const txt = dlg.textContent || '';
                    if (txt.includes('Watch in YouTube app') || txt.includes('Get the best experience') || txt.includes('Open App')) {
                        const closeBtn = dlg.querySelector('button[aria-label="Close" i], button[aria-label="Dismiss" i], .close-button, #close-button');
                        if (closeBtn) { try { closeBtn.click(); } catch (e) {} }
                        setDisplay(dlg, 'none');
                    }
                }
            } finally {
                running = false;
            }
        }

        function scheduleHandleAds() {
            if (scheduled) return;
            scheduled = true;
            setTimeout(() => {
                scheduled = false;
                handleAds();
            }, 400);
        }

        // 4. Instant SPA Bottom-Tab Navigation
        window.__dsmNavigateTab = function(tabName, fallbackUrl) {
            try {
                const pivotItems = document.querySelectorAll('ytm-pivot-bar-item-renderer');
                if (pivotItems && pivotItems.length > 0) {
                    const targets = {
                        home: ['home', 'pivot-w2w'],
                        shorts: ['shorts', 'pivot-shorts'],
                        subscriptions: ['subscriptions', 'pivot-subs'],
                        you: ['you', 'library', 'pivot-library']
                    };
                    const keys = targets[tabName] || [];
                    for (let i = 0; i < pivotItems.length; i++) {
                        const item = pivotItems[i];
                        const clickable = item.querySelector('div[role="tab"], a, button') || item;
                        const label = ((item.textContent || '') + ' ' + (clickable.getAttribute('aria-label') || '') + ' ' + (item.className || '') + ' ' + (clickable.className || '')).toLowerCase();
                        if (keys.some(k => label.includes(k))) {
                            clickable.click();
                            return true;
                        }
                    }
                }
            } catch (e) {}
            if (fallbackUrl) {
                window.location.href = fallbackUrl;
            }
            return false;
        };

        // 5. Native iOS Picture-in-Picture trigger
        window.__dsmEnterPiP = function() {
            const video = document.querySelector('#movie_player video, ytm-player video, #player-container-id video, video');
            if (!video) return false;
            try {
                if (typeof video.webkitSetPresentationMode === 'function') {
                    const mode = video.webkitPresentationMode === 'picture-in-picture' ? 'inline' : 'picture-in-picture';
                    video.webkitSetPresentationMode(mode);
                    return true;
                }
                if (document.pictureInPictureEnabled && typeof video.requestPictureInPicture === 'function') {
                    video.requestPictureInPicture();
                    return true;
                }
            } catch (e) {}
            return false;
        };

        // 6. Media event listeners for instant ad skipping
        function onMediaEvent(e) {
            const target = e.target;
            if (!target || target.tagName !== 'VIDEO') return;
            target.setAttribute('playsinline', '');
            target.setAttribute('webkit-playsinline', '');
            checkAndSkipVideoAd(target);
        }
        document.addEventListener('loadedmetadata', onMediaEvent, true);
        document.addEventListener('canplay', onMediaEvent, true);
        document.addEventListener('playing', onMediaEvent, true);
        document.addEventListener('timeupdate', onMediaEvent, true);

        const observer = new MutationObserver(scheduleHandleAds);
        observer.observe(document.documentElement, { childList: true, subtree: true });
        setInterval(handleAds, 2000);

        // 7. Bridge web Voice Mic & Search Pill to Native iOS UI
        document.addEventListener('click', function(e) {
            const rawTarget = e.target;
            if (!rawTarget || !rawTarget.closest) return;

            const voiceTarget = rawTarget.closest(
                'button[aria-label*="voice" i], button[aria-label*="សំឡេង"], #voice-search-button, ytm-voice-search-button'
            );
            if (voiceTarget && window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.dsmBridge) {
                e.preventDefault();
                e.stopPropagation();
                window.webkit.messageHandlers.dsmBridge.postMessage({ action: 'startVoiceSearch' });
                return;
            }

            const searchTarget = rawTarget.closest(
                'ytm-search-bar-entry-point-renderer, ytm-search-box-entry-point-renderer, .search-bar-entry-point, button[aria-label="Search YouTube" i]'
            );
            if (searchTarget && window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.dsmBridge) {
                e.preventDefault();
                e.stopPropagation();
                window.webkit.messageHandlers.dsmBridge.postMessage({ action: 'openSearch' });
            }
        }, true);
    })();
    """#
}
