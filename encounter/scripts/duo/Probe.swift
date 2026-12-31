// Compiled only in a separate, disposable Simulator diagnostic bundle.
import UIKit
import WebKit

@MainActor final class Probe: NSObject, WKScriptMessageHandler {
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let line = message.body as? String else { return }
        if line == "RJ landscape" || line == "RJ portrait" {
            let target: UIInterfaceOrientationMask = line == "RJ landscape" ? .landscape : .portrait
            message.webView?.window?.windowScene?.requestGeometryUpdate(.iOS(interfaceOrientations: target)) { error in
                NSLog("RJ orientation error %@", error.localizedDescription)
            }
        }
        // Do not forward page logs from arbitrary assets or write save contents.
        if line.hasPrefix("RJ ") { FileHandle.standardError.write(Data((line + "\n").utf8)) }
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
        console.log = (...args) => {
            const line = args.join(" ");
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
                report("first resize " + JSON.stringify({css: [innerWidth, innerHeight],
                    scale: devicePixelRatio, drawable: [canvas.width, canvas.height]}));
                size.disconnect();
            });
            size.observe(canvas, {attributes: true, attributeFilter: ["width", "height"]});
        });
        window.addEventListener("webglcontextlost", e => {
            report("context lost " + JSON.stringify({ms: performance.now(),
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
                    if (n <= 2 || (n & (n - 1)) === 0) report("GL " + name + " #" + n + " at " + start);
                    const result = call.apply(this, args);
                    const elapsed = performance.now() - start;
                    if (elapsed > 100) report("GL " + name + " #" + n + " took " + elapsed);
                    return result;
                };
            }
        }
        window.outputs = [];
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
        shop.evaluateJavaScript("""
            if (!window.replayWeekReady) {
                window.replayWeekReady = true;
                const gl = canvas.getContext("webgl2");
                report(JSON.stringify({ready_ms: performance.now(), audio: outputs.map(c => [c.state,c.currentTime]),
                    width: innerWidth, height: innerHeight, scale: devicePixelRatio,
                    canvas: [canvas.width,canvas.height],
                    buffer: [gl.drawingBufferWidth, gl.drawingBufferHeight],
                    attributes: gl.getContextAttributes()}));
                window.shopReady?.();
            }
            """)
    }
}
