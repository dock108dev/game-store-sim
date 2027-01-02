import UIKit
import WebKit

@main
final class App: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: nil, sessionRole: session.role)
        config.delegateClass = Scene.self
        return config
    }
}

@objc(DuoScene) final class Scene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        window.rootViewController = Shop()
        window.makeKeyAndVisible()
        self.window = window
    }

    func sceneWillResignActive(_ scene: UIScene) {
        (window?.rootViewController as? Shop)?.suspendDisplay()
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        (window?.rootViewController as? Shop)?.resumeDisplay()
    }
}

final class Shop: UIViewController, WKNavigationDelegate {
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    private let useUniforms = ProcessInfo.processInfo.environment["REPLAY_INLINE_UNIFORMS"] == "1"
    private var web: WKWebView?
    private let curtain = UIButton(type: .system)
    private let quiet = UIButton(type: .system)
    private var opening = false
    private var checking = false
    private var waitingForFrame = false
    private var missedProbe = false
    private var activation = 0
    private var deadline = Date.distantPast
    private var watchdog: Timer?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        curtain.backgroundColor = UIColor(red: 0.06, green: 0.13, blue: 0.2, alpha: 1)
        curtain.setTitleColor(.white, for: .normal)
        curtain.titleLabel?.numberOfLines = 0
        curtain.titleLabel?.textAlignment = .center
        curtain.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        curtain.addTarget(self, action: #selector(start), for: .touchUpInside)
        view.addSubview(curtain)
        fit(curtain)
        quiet.setTitle("Reopen without sound", for: .normal)
        quiet.setTitleColor(.systemYellow, for: .normal)
        quiet.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        quiet.addTarget(self, action: #selector(startQuietly), for: .touchUpInside)
        quiet.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(quiet)
        NSLayoutConstraint.activate([
            quiet.centerXAnchor.constraint(equalTo: curtain.centerXAnchor),
            quiet.bottomAnchor.constraint(equalTo: curtain.bottomAnchor, constant: -20),
            quiet.heightAnchor.constraint(greaterThanOrEqualToConstant: 48)
        ])
        openShop(silent: ProcessInfo.processInfo.arguments.contains("--silent-diagnostic"))
        watchdog = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.inspect()
        }
    }

    #if REPLAY_CHECKS
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let shop = web {
            NSLog("RJ layout wall_ms %.0f bounds %@ web frame %@ native scale %.1f safe insets %@",
                  Date().timeIntervalSince1970 * 1000, String(describing: view.bounds),
                  String(describing: shop.frame), Double(view.traitCollection.displayScale),
                  String(describing: view.safeAreaInsets))
        }
    }
    #endif

    private func fit(_ child: UIView) {
        child.translatesAutoresizingMaskIntoConstraints = false
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            child.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            child.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            child.topAnchor.constraint(equalTo: safe.topAnchor),
            child.bottomAnchor.constraint(equalTo: safe.bottomAnchor)
        ])
    }

    @objc private func start() { openShop(silent: false) }
    @objc private func startQuietly() { openShop(silent: true) }

    private func openShop(silent: Bool) {
        guard web == nil else { return }
        quiet.isHidden = true
        curtain.isEnabled = false
        curtain.setTitle("Opening Replay Junction…", for: .normal)
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(Assets(), forURLScheme: "replay")
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        // In a Simulator with constrained graphics, optionally render one
        // pixel per point. Keep the viewport, touch points and safe area intact.
        if ProcessInfo.processInfo.environment["REPLAY_STANDARD_DENSITY"] == "1" {
            config.userContentController.addUserScript(WKUserScript(
                source: "Object.defineProperty(window, 'devicePixelRatio', {value: 1, configurable: true});",
                injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        if useUniforms {
            guard let file = Bundle.main.url(forResource: "SimulatorUniforms", withExtension: "txt"),
                  let script = try? String(contentsOf: file, encoding: .utf8) else {
                curtain.setTitle("Simulator graphics support is missing.", for: .normal)
                return
            }
            NSLog("Replay Junction using ordinary uniforms")
            config.userContentController.addUserScript(WKUserScript(
                source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        // A diagnostic run can isolate the simulator audio path without touching host audio.
        if silent {
            config.userContentController.addUserScript(WKUserScript(
                source: "window.AudioContext = window.webkitAudioContext = undefined;",
                injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        // Stop dispatch in the page immediately on a WebGL loss, even
        // between native probes. A lost context is never reused.
        config.userContentController.addUserScript(WKUserScript(source: """
            window.replaySimulator = true;
            // WebKit can create the mixer in a suspended state, or interrupt
            // it during backgrounding. Reuse Godot's context after a verified
            // foreground frame. Never create a second mixer or alter mute.
            if (window.AudioContext) {
                let output;
                window.AudioContext = new Proxy(window.AudioContext, {
                    construct(type, args, target) {
                        output = Reflect.construct(type, args, target);
                        return output;
                    }
                });
                window.replayResumeOutput = () => {
                    if (output && ['suspended','interrupted'].includes(output.state)) {
                        // A gesture may still be required. Leave the live shop
                        // intact so Godot can retry on the next interaction.
                        output.resume().catch(() => console.warn('Replay Junction audio still suspended'));
                    }
                };
            }
            window.addEventListener('webglcontextlost', () => {
                window.replayDisplayLost = true;
                document.dispatchEvent(new Event('replaydisplaychange'));
            }, true);
            // Register before the engine. A drag in progress can keep moving
            // after context loss even if no further pointer goes down.
            const guardInput = event => {
                if (window.replayDisplayLost || window.replayHoldInput) event.stopImmediatePropagation();
            };
            for (const name of ['pointerdown','pointerup','pointermove','pointercancel',
                                'touchstart','touchend','touchmove','touchcancel',
                                'mousedown','mouseup','mousemove','wheel','click','keydown','keyup']) {
                window.addEventListener(name, guardInput, true);
            }
            """, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        #if REPLAY_CHECKS
        Probe.observe(config, silent: silent)
        #endif
        let shop = WKWebView(frame: .zero, configuration: config)
        shop.scrollView.isScrollEnabled = false
        shop.scrollView.contentInsetAdjustmentBehavior = .never
        shop.navigationDelegate = self
        shop.isUserInteractionEnabled = false
        view.insertSubview(shop, belowSubview: curtain)
        fit(shop)
        web = shop
        opening = true
        waitingForFrame = false
        checking = false
        deadline = Date().addingTimeInterval(30)
        shop.load(URLRequest(url: URL(string: "replay://shop/index.html")!))
    }

    // A missing snapshot does not prove context loss. Block UIKit and
    // cancel in-flight shop input immediately, keeping the original deadline.
    private func holdInput(_ shop: WKWebView) {
        shop.isUserInteractionEnabled = false
        guard !waitingForFrame, curtain.isHidden else { return }
        waitingForFrame = true
        #if REPLAY_CHECKS
        Probe.event("hold", activation)
        #endif
        curtain.setTitle("Checking the shop display…", for: .normal)
        curtain.isHidden = false
        shop.evaluateJavaScript("""
            window.replayHoldInput = true;
            document.dispatchEvent(new Event('replaydisplaychange'));
            """)
    }

    // The CSS and drawable dimensions can change before UIKit has finished
    // rotating the WebKit layer. Invalidate old snapshots and stale touches
    // immediately. Only a new watchdog sample may reopen the shop.
    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        activation += 1
        checking = false
        if let shop = web { holdInput(shop) }
    }

    // The watchdog may not tick at all during a suspension. Never authorize
    // new taps using a snapshot requested before the interruption.
    func suspendDisplay() {
        activation += 1
        #if REPLAY_CHECKS
        Probe.event("inactive", activation)
        #endif
        checking = false
        if let shop = web { holdInput(shop) }
    }

    func resumeDisplay() {
        #if REPLAY_CHECKS
        Probe.event("active", activation)
        #endif
        guard web != nil else { return }
        deadline = Date().addingTimeInterval(30)
        inspect()
    }

    // WebKit can keep dispatching taps after the GPU process goes away.
    // Probe the displayed surface too, even when JavaScript is responsive.
    private func inspect() {
        guard let shop = web else { return }
        guard view.window?.windowScene?.activationState == .foregroundActive else {
            deadline = Date().addingTimeInterval(30)
            holdInput(shop)
            return
        }
        if Date() > deadline { return stop(shop, "Display timeout") }
        guard transitionCoordinator == nil else {
            holdInput(shop)
            return
        }
        // A GPU crash can leave a snapshot pending for several seconds.
        // Stop accepting taps on the first missed probe, before the retry timeout.
        guard !checking, !shop.isLoading else {
            // Invalidate any request that predates an input hold. While
            // already covered, the first fresh read may itself take >1s.
            if checking && curtain.isHidden { missedProbe = true }
            holdInput(shop)
            return
        }
        checking = true
        missedProbe = false
        let requestedDuring = activation
        shop.evaluateJavaScript("""
            (() => {
                if (window.replayDisplayLost) return "lost-signal";
                if (window.replayAudioDenied) return "audio";
                if (document.getElementById("status")) return "starting";
                const gl = document.getElementById("canvas")?.getContext("webgl2");
                if (!gl) return "no-context";
                if (gl.isContextLost()) return "lost-context";
                // The Web export removes its splash before WebKit has
                // composited the first shop frame. Do not ask the GPU to
                // snapshot that surface during initial shader compilation.
                // Leave the curtain, loss checks and deadline in force.
                if (\(useUniforms) && !window.replayPresented) {
                    if (!window.replayAwaitingPaint) {
                        window.replayAwaitingPaint = true;
                        requestAnimationFrame(() => requestAnimationFrame(() => {
                            window.replayPresented = true;
                            window.report?.("paint opportunity wall_ms " + Date.now());
                        }));
                    }
                    return "starting";
                }
                if (window.replayHoldInput &&
                    (gl.drawingBufferWidth > gl.drawingBufferHeight) !== (innerWidth > innerHeight)) {
                    return "starting";
                }
                return "ready";
            })()
            """) { [weak self] value, error in
            guard let self, shop === self.web, self.activation == requestedDuring else { return }
            if let error = error as NSError? {
                NSLog("Replay Junction renderer check failed %@ %ld", error.domain, error.code)
                return self.stop(shop, "Renderer unavailable")
            }
            if let result = value as? String, ["lost-signal", "no-context", "lost-context"].contains(result) {
                NSLog("Replay Junction renderer check %@", result)
                return self.stop(shop, "Renderer unavailable")
            }
            if value as? String == "audio" { return self.stop(shop, "Audio unavailable") }
            guard value as? String == "ready" else { self.checking = false; return }
            let settings = WKSnapshotConfiguration()
            settings.snapshotWidth = 48
            settings.afterScreenUpdates = false
            #if REPLAY_CHECKS
            Probe.event("request", requestedDuring)
            #endif
            shop.takeSnapshot(with: settings) { [weak self] image, _ in
                guard let self, shop === self.web, self.activation == requestedDuring else { return }
                self.checking = false
                // A pre-hold snapshot can finish late. Only a fresh probe
                // can restore input, and stale results never extend timeout.
                guard !self.missedProbe, Date() <= self.deadline else {
                    #if REPLAY_CHECKS
                    Probe.event("late", requestedDuring)
                    #endif
                    return
                }
                guard self.view.window?.windowScene?.activationState == .foregroundActive else { return }
                guard let surface = image?.cgImage, Self.visible(surface) else {
                    #if REPLAY_CHECKS
                    Probe.event(image == nil ? "missing" : "flat", requestedDuring)
                    #endif
                    if self.curtain.isHidden {
                        NSLog("Replay Junction display probe: %@", image == nil ? "missing" : "flat")
                    }
                    self.holdInput(shop)
                    return
                }
                self.opening = false
                if !self.curtain.isHidden {
                    NSLog("Replay Junction display ready")
                    shop.evaluateJavaScript("window.replayResumeOutput?.()")
                }
                if self.waitingForFrame {
                    self.waitingForFrame = false
                    shop.evaluateJavaScript("""
                        window.replayHoldInput = false;
                        document.dispatchEvent(new Event('replaydisplaychange'));
                        """)
                }
                self.deadline = Date().addingTimeInterval(8)
                shop.isUserInteractionEnabled = true
                self.curtain.isHidden = true
                #if REPLAY_CHECKS
                Probe.event("visible", requestedDuring)
                Probe.visible(shop)
                #endif
            }
        }
    }

    static func visible(_ frame: CGImage) -> Bool {
        // The shop is opaque. A snapshot during rotation can have a detailed
        // top half but a transparent band where the buttons should be.
        var rgba = [UInt8](repeating: 0, count: 16 * 16 * 4)
        let covered = rgba.withUnsafeMutableBytes { pixels -> Bool in
            guard let context = CGContext(data: pixels.baseAddress, width: 16, height: 16,
                bitsPerComponent: 8, bytesPerRow: 64, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)
            else { return false }
            context.draw(frame, in: CGRect(x: 0, y: 0, width: 16, height: 16))
            // Allow a fractional edge pixel in the scaled watchdog snapshot.
            return stride(from: 3, to: pixels.count, by: 4).allSatisfy { pixels[$0] >= 224 }
        }
        guard covered else { return false }
        var gray = [UInt8](repeating: 0, count: 16 * 16)
        return gray.withUnsafeMutableBytes { pixels in
            guard let context = CGContext(data: pixels.baseAddress, width: 16, height: 16,
                bitsPerComponent: 8, bytesPerRow: 16, space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.draw(frame, in: CGRect(x: 0, y: 0, width: 16, height: 16))
            return Int(pixels.max() ?? 0) - Int(pixels.min() ?? 0) > 12
        }
    }

    private func stop(_ shop: WKWebView, _ reason: String) {
        guard shop === web else { return }
        NSLog("Replay Junction stopped: %@", reason)
        web = nil
        shop.isUserInteractionEnabled = false
        shop.navigationDelegate = nil
        shop.stopLoading()
        shop.removeFromSuperview()
        // Keep the WebKit cause in the log. A first launch may have no save.
        let retry = curtain.isHidden || waitingForFrame
            ? "The shop stopped responding.\nTap to reopen from the last save."
            : "The shop couldn’t open.\nTap to try again."
        let message = reason == "Audio unavailable"
            ? "Audio couldn’t start.\nTap to retry or reopen without sound."
            : retry
        curtain.setTitle(message, for: .normal)
        quiet.isHidden = false
        curtain.isEnabled = true
        curtain.isHidden = false
        #if REPLAY_CHECKS
        if reason == "Renderer unavailable" && ProcessInfo.processInfo.arguments.contains("--retry-loss") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                self.curtain.sendActions(for: .touchUpInside)
            }
        }
        if reason == "Audio unavailable" && ProcessInfo.processInfo.arguments.contains("--deny-audio") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                self.quiet.sendActions(for: .touchUpInside)
            }
        }
        #endif
    }

    // Cold WebKit process launch and the subsequent WebAssembly boot
    // are separate waits. Grant one more bounded interval only after the
    // bundled document arrives, with input still covered.
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard webView === web, opening else { return }
        opening = false
        // The opt-in renderer links twice to reflect the original uniform
        // layout. Only allow extra time while the initial curtain is up.
        deadline = Date().addingTimeInterval(useUniforms ? 90 : 30)
        NSLog("Replay Junction document loaded at %@, native scale %@, safe insets %@",
              String(describing: webView.bounds.size), String(describing: view.traitCollection.displayScale),
              String(describing: view.safeAreaInsets))
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        stop(webView, "Web process stopped")
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        stop(webView, "Shop unavailable")
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        stop(webView, "Shop could not start")
    }

    deinit { watchdog?.invalidate() }
}

final class Assets: NSObject, WKURLSchemeHandler {
    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        let types = ["html": "text/html", "js": "text/javascript", "png": "image/png",
                     "wasm": "application/wasm", "pck": "application/octet-stream"]
        guard let url = task.request.url, url.host == "shop", url.path == "/" + url.lastPathComponent,
              let mime = types[url.pathExtension],
              let file = Bundle.main.url(forResource: url.lastPathComponent, withExtension: nil, subdirectory: "web"),
              let data = try? Data(contentsOf: file, options: .mappedIfSafe) else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        task.didReceive(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: [
            "Content-Type": mime, "Content-Length": String(data.count)
        ])!)
        task.didReceive(data)
        task.didFinish()
        #if REPLAY_CHECKS
        if ["index.html", "index.pck"].contains(url.lastPathComponent) {
            NSLog("RJ asset %@ bytes=%ld", url.lastPathComponent, data.count)
        }
        #endif
    }
    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}
