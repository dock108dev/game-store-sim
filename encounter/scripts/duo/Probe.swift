// Compiled only in a separate, disposable Simulator diagnostic bundle.
import UIKit
import WebKit

@MainActor final class Probe: NSObject, WKScriptMessageHandler {
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let line = message.body as? String else { return }
        if line == "RJ landscape" || line == "RJ portrait" {
            guard Self.rotationControl() else {
                NSLog("RJ FAIL incomplete frame control")
                return
            }
            let target: UIInterfaceOrientationMask = line == "RJ landscape" ? .landscape : .portrait
            message.webView?.window?.windowScene?.requestGeometryUpdate(.iOS(interfaceOrientations: target)) { error in
                NSLog("RJ orientation error %@", error.localizedDescription)
            }
        }
        if let shop = message.webView {
            switch line {
            case let stage where stage.range(of: "^RJ visual [a-z0-9-]{1,40}$", options: .regularExpression) != nil:
                capture(shop, String(stage.dropFirst(10)))
            case "RJ CUP running": capture(shop, "race")
            case "RJ CUP progress": capture(shop, "progress")
            case "RJ CUP Kit unpaid $27, #184": capture(shop, "scanned")
            case "RJ Ellis walking": capture(shop, "walking")
            case "RJ Ellis waiting": capture(shop, "waiting")
            case "RJ Ellis unpaid": capture(shop, "unpaid")
            case "RJ layout landscape": capture(shop, "landscape")
            case "RJ layout portrait": capture(shop, "portrait")
            default: break
            }
        }
        // Do not forward page logs from arbitrary assets or write save contents.
        if line.hasPrefix("RJ ") { FileHandle.standardError.write(Data((line + "\n").utf8)) }
    }

    // Reproduce the partial WebKit snapshot with the same non-flat upper
    // half in both images. Only the complete one may authorize input.
    private static func rotationControl() -> Bool {
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 48, height: 96), format: format)
        func visible(height: CGFloat) -> Bool {
            let image = renderer.image { surface in
                surface.cgContext.clear(CGRect(x: 0, y: 0, width: 48, height: 96))
                UIColor.white.setFill()
                surface.fill(CGRect(x: 0, y: 0, width: 48, height: height))
                UIColor.black.setFill()
                surface.fill(CGRect(x: 0, y: 0, width: 24, height: height))
            }
            guard let frame = image.cgImage else { return false }
            return Shop.visible(frame)
        }
        return visible(height: 96) && !visible(height: 68)
    }

    // The test driver waits for each non-flat image to reach disk before
    // progressing the race or checkout. No driver or files in the playable app.
    private func capture(_ shop: WKWebView, _ stage: String) {
        shop.takeSnapshot(with: nil) { image, _ in
            guard let surface = image?.cgImage, Shop.visible(surface), let data = image?.pngData() else {
                NSLog("RJ FAIL missing, partial or flat capture %@", stage)
                return
            }
            do {
                let url = FileManager.default.temporaryDirectory.appendingPathComponent(stage + ".png")
                try data.write(to: url, options: .atomic)
                NSLog("RJ captured %@ bytes=%ld", stage, data.count)
                shop.evaluateJavaScript("window.replayCaptureDone = '\(stage)'")
            } catch {
                NSLog("RJ FAIL capture write %@", stage)
            }
        }
    }

    private static let trace = ProcessInfo.processInfo.arguments.contains("--display-trace")

    static func event(_ result: String, _ activation: Int) {
        if trace || ["hold", "late", "inactive", "flat", "missing"].contains(result) {
            NSLog("RJ snapshot %@ wall_ms %.0f activation %ld", result,
                  Date().timeIntervalSince1970 * 1000, activation)
        }
    }

    private static let ephemeral = WKWebsiteDataStore.nonPersistent()

    static func observe(_ config: WKWebViewConfiguration, silent: Bool) {
        if ProcessInfo.processInfo.arguments.contains("--fresh-start") {
            // New process, new shop. Silent retry uses the same data store.
            config.websiteDataStore = ephemeral
        }
        let controller = config.userContentController
        controller.add(Probe(), name: "results")
        let deny = !silent && ProcessInfo.processInfo.arguments.contains("--deny-audio")
        let bridge = """
        window.report = text => webkit.messageHandlers.results.postMessage("RJ " + text);
        // Keep the failure signal even if the engine later prints COMPLETE.
        // Do not forward arbitrary stderr or serialized application state.
        const engineError = line => {
            if (!(window.profileConfig || window.replayWeek) || !/^(SCRIPT ERROR:|ERROR:)/.test(line)) return false;
            report("ERROR engine " + (line.startsWith("SCRIPT") ? "script" : "runtime"));
            return true;
        };
        const originalError = console.error.bind(console);
        console.error = (...args) => {
            engineError(args.join(" "));
            originalError(...args);
        };
        console.log = (...args) => {
            const line = args.join(" ");
            if (engineError(line)) return;
            if (line.startsWith("RJ ")) report(line.slice(3));
            else if (/^(REHYDRATE|BOUNDS|STOCK|CAPACITY|RECEIPT|READ |TAP |FRAME |WEEK |PROFILE|ROUTE|PROBE|REPORT|AUDIO|RUN |READY|CHECKPOINT|PASS |STOP )/.test(line))
                report(line);
        };
        const reportError = reason => {
            const expected = window.replayAudioDenied && String(reason).includes("Audio denied by probe");
            report((expected ? "DENIED " : "ERROR ") + reason);
        };
        window.addEventListener("error", e => reportError(e.message));
        window.addEventListener("unhandledrejection", e => reportError(e.reason));
        document.addEventListener("visibilitychange", () => report("hidden=" + document.hidden));
        document.addEventListener("DOMContentLoaded", () => {
            const canvas = document.getElementById("canvas");
            if (!canvas) return;
            const size = new MutationObserver(() => {
                report("first resize " + JSON.stringify({wall_ms: Date.now(), css: [innerWidth, innerHeight],
                    scale: devicePixelRatio, drawable: [canvas.width, canvas.height]}));
                size.disconnect();
            });
            size.observe(canvas, {attributes: true, attributeFilter: ["width", "height"]});
        });
        window.addEventListener("webglcontextlost", e => {
            report("context lost " + JSON.stringify({wall_ms: Date.now(), ms: performance.now(),
                drawable: [e.target.width, e.target.height], scale: devicePixelRatio,
                hidden: document.hidden, message: e.statusMessage}));
        }, true);
        if (\(ProcessInfo.processInfo.arguments.contains("--trace-gl"))) {
            const proto = WebGL2RenderingContext.prototype;
            for (const name of ["compileShader", "linkProgram", "getProgramParameter", "getShaderParameter",
                                "texImage2D", "texStorage2D", "compressedTexImage2D", "renderbufferStorageMultisample",
                                "drawElements", "drawArrays", "drawElementsInstanced", "drawArraysInstanced",
                                "blitFramebuffer", "readPixels"]) {
                const call = proto[name];
                let count = 0;
                proto[name] = function(...args) {
                    const n = ++count;
                    const start = performance.now();
                    if (!window.replayWeekReady && (n <= 2 || (n & (n - 1)) === 0))
                        report("GL " + name + " #" + n + " wall_ms " + Date.now());
                    const result = call.apply(this, args);
                    const elapsed = performance.now() - start;
                    if (elapsed > 100) report("GL " + name + " #" + n + " took " + elapsed + " wall_ms " + Date.now());
                    return result;
                };
            }
        }
        window.outputs = [];
        if (\(trace)) {
            const event = e => report("lifecycle " + JSON.stringify({
                wall_ms: Date.now(), event: e.type, hidden: document.hidden, focus: document.hasFocus(),
                held: !!window.replayHoldInput, lost: !!window.replayDisplayLost,
                audio: outputs.map(c => [c.state, c.currentTime])
            }));
            for (const name of ["visibilitychange", "replaydisplaychange"])
                document.addEventListener(name, event);
            for (const name of ["focus", "blur", "pagehide", "pageshow"])
                window.addEventListener(name, event);
        }
        if (window.AudioContext) {
            window.AudioContext = class extends AudioContext {
                constructor(...args) {
                    if (\(deny)) throw new DOMException("Audio denied by probe", "NotAllowedError");
                    super(...args);
                    outputs.push(this);
                }
            };
        }
        """
        controller.addUserScript(WKUserScript(source: bridge, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        if let url = Bundle.main.url(forResource: "probe", withExtension: "js", subdirectory: "web"),
           let script = try? String(contentsOf: url, encoding: .utf8) {
            controller.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
    }

    static func visible(_ shop: WKWebView) {
        // Called only on a fresh non-flat snapshot in the foreground scene.
        let key = shop.window?.isKeyWindow == true && shop.isUserInteractionEnabled
        shop.evaluateJavaScript("""
            window.replayKeyWindow = \(key);
            if (!window.replayKeyWindow && window.profileProbe?.active) {
                window.profileProbe.fault ||= "lost native key window";
            }
            if (!window.replayWeekReady) {
                window.replayWeekReady = true;
                const gl = canvas.getContext("webgl2");
                report(JSON.stringify({wall_ms: Date.now(), ready_ms: performance.now(), audio: outputs.map(c => [c.state,c.currentTime]),
                    width: innerWidth, height: innerHeight, scale: devicePixelRatio,
                    canvas: [canvas.width,canvas.height],
                    buffer: [gl.drawingBufferWidth, gl.drawingBufferHeight],
                    attributes: gl.getContextAttributes()}));
                window.shopReady?.();
            }
            """)
    }
}
