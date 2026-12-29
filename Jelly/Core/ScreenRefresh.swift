//
//  ScreenRefresh.swift
//  Jelly
//
//  Silent quick refresh after a wallpaper install: restarts SpringBoard with
//  the NeoSpring WebKit memory-pressure technique (credits: rooootdev,
//  skadz108, neonmodder123, as in Placard, GPL-3.0) so PosterBoard re-reads
//  its descriptor store and the new pack shows up in the wallpaper gallery.
//  Runs without any visible text or controls — only the respring itself.
//

import SwiftUI
import UIKit
import WebKit

@MainActor
final class ScreenRefresh {
    static let shared = ScreenRefresh()

    private var window: UIWindow?
    private var startedAt: Date?
    private var sawResign = false
    private var observing = false

    private init() {}

    func trigger() {
        guard window == nil else { return }
        startedAt = Date()
        sawResign = false
        observeIfNeeded()
        present()
        // Safety net: if SpringBoard did not restart, drop the window and open
        // PosterBoard so it reloads its descriptor store the other way.
        DispatchQueue.main.asyncAfter(deadline: .now() + 6.5) { [weak self] in
            guard let self, self.window != nil else { return }
            let restarted = self.sawResign
            self.finish()
            if !restarted {
                PosterBoardLauncher.openPosterBoard()
            }
        }
    }

    private func present() {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else {
            return
        }
        let window = UIWindow(windowScene: scene)
        window.windowLevel = .alert + 1
        window.backgroundColor = .black
        window.rootViewController = UIHostingController(rootView: SilentNeoSpring())
        window.isHidden = false
        self.window = window
    }

    private func finish() {
        window?.isHidden = true
        window = nil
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
                if let self, self.window != nil { self.sawResign = true }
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
        guard window != nil, sawResign,
              let startedAt, Date().timeIntervalSince(startedAt) > 1.5 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            self?.finish()
        }
    }
}

/// Black full-screen WebKit view that drives the silent respring.
private struct SilentNeoSpring: View {
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            NeoSpringView()
                .ignoresSafeArea()
        }
        .allowsHitTesting(false)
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
