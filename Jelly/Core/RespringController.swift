//
//  RespringController.swift
//  Jelly
//
//  Quick phone "reboot": restarts SpringBoard (a respring) so iOS re-reads
//  PosterBoard wallpapers and interface changes without a full reboot.
//  Uses the NeoSpring WebKit memory-pressure technique
//  (credits: rooootdev, skadz108, neonmodder123), as in Placard (GPL-3.0).
//
//  The overlay lives in its own high-level window so it covers sheets and
//  full-screen covers and the WebKit view is always rendered, never occluded.
//

import SwiftUI
import UIKit
import WebKit

@MainActor
final class RespringController: ObservableObject {
    @Published private(set) var isRespiring = false

    private var overlayWindow: UIWindow?
    private var startedAt: Date?
    private var sawResign = false
    private var observing = false

    func trigger() {
        guard !isRespiring else { return }
        isRespiring = true
        startedAt = Date()
        sawResign = false
        observeIfNeeded()
        presentOverlay()
        // Safety net: if SpringBoard did not restart (or the app never came
        // back), drop the overlay and fall back to opening PosterBoard so the
        // wallpaper gallery still reloads.
        DispatchQueue.main.asyncAfter(deadline: .now() + 10.0) { [weak self] in
            guard let self, self.isRespiring else { return }
            self.finish()
            if UIApplication.shared.applicationState == .active {
                PosterBoardRefresh.openPosterBoard()
            }
        }
    }

    private func presentOverlay() {
        guard overlayWindow == nil else { return }
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else {
            return
        }
        let window = UIWindow(windowScene: scene)
        window.windowLevel = .alert + 1
        window.backgroundColor = .black
        window.rootViewController = UIHostingController(rootView: RespringOverlay())
        window.isHidden = false
        overlayWindow = window
    }

    private func finish() {
        isRespiring = false
        overlayWindow?.isHidden = true
        overlayWindow = nil
    }

    private func observeIfNeeded() {
        guard !observing else { return }
        observing = true
        let center = NotificationCenter.default
        center.addObserver(
            forName: UIApplication.willResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                if let self, self.isRespiring { self.sawResign = true }
            }
        }
        center.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.appBecameActive() }
        }
    }

    private func appBecameActive() {
        // The app was pushed to the background and came back: SpringBoard
        // restarted, so the refresh worked.
        guard isRespiring, sawResign,
              let startedAt, Date().timeIntervalSince(startedAt) > 1.5 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            guard let self, self.isRespiring else { return }
            self.finish()
        }
    }
}

/// Full-screen black overlay that drives the respring and shows progress.
struct RespringOverlay: View {
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            NeoSpringView()
                .ignoresSafeArea()
            VStack(spacing: 10) {
                ProgressView().tint(.white)
                Text(Localizer.shared.t("respring_in_progress"))
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(Color.black.opacity(0.6), in: Capsule())
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
            .allowsHitTesting(false)
        }
    }
}

/// NeoSpring's iframe-based WebKit respring payload.
struct NeoSpringView: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let preferences = WKWebpagePreferences()
        preferences.allowsContentJavaScript = true
        configuration.defaultWebpagePreferences = preferences

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.isOpaque = true
        webView.backgroundColor = .black
        webView.scrollView.backgroundColor = .black
        webView.scrollView.isScrollEnabled = false
        webView.loadHTMLString(Self.document, baseURL: nil)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    private static let document = #"""
    <!DOCTYPE html>
    <html>
      <head>
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>html,body,iframe{margin:0;width:100%;height:100%;border:0;background:#000;overflow:hidden}</style>
      </head>
      <body>
        <iframe id="frame" srcdoc="" sandbox="allow-forms allow-modals allow-orientation-lock allow-pointer-lock allow-popups allow-presentation allow-scripts"></iframe>
        <script>
          const frame = document.getElementById('frame');
          const payload = `
            <html><body style="margin:0;background:#000;overflow:hidden"><script>
              const container = document.createElement('div');
              container.style.cssText = 'perspective:1px;perspective-origin:9999999% 9999999%;';
              document.body.appendChild(container);
              for (let i = 0; i < 500; i++) {
                const layer = document.createElement('div');
                layer.style.cssText = 'position:absolute;width:100vw;height:100vh;backdrop-filter:blur(100px);-webkit-backdrop-filter:blur(100px);transform:translate3d(100000px,100000px,' + i + 'px) rotateY(90deg);';
                container.appendChild(layer);
              }
              setInterval(() => {
                navigator.share({title:'R',text:'R'.repeat(100000)}).catch(() => {});
                const bytes = new Uint8Array(1024 * 1024 * 10);
                crypto.getRandomValues(bytes);
              }, 0);
            <\/script></body></html>`;
          frame.srcdoc = payload;
        </script>
      </body>
    </html>
    """#
}
