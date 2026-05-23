//
//  CameraMetalView.swift
//  MeteorShower / RenderKit
//
//  NSViewRepresentable that wires CameraMetalRenderer to an MTKView,
//  so SwiftUI can render the live camera passthrough.
//

import SwiftUI
import MetalKit

#if os(macOS)
public struct CameraMetalView: NSViewRepresentable {
    public let renderer: CameraMetalRenderer

    public init(renderer: CameraMetalRenderer) { self.renderer = renderer }

    public func makeNSView(context: Context) -> MTKView { makeView() }
    public func updateNSView(_ nsView: MTKView, context: Context) {}
}
#else
public struct CameraMetalView: UIViewRepresentable {
    public let renderer: CameraMetalRenderer

    public init(renderer: CameraMetalRenderer) { self.renderer = renderer }

    public func makeUIView(context: Context) -> MTKView { makeView() }
    public func updateUIView(_ uiView: MTKView, context: Context) {}
}
#endif

private extension CameraMetalView {
    func makeView() -> MTKView {
        let view = MTKView(frame: .zero, device: renderer.device)
        view.colorPixelFormat = .bgra8Unorm
        view.framebufferOnly = true
        view.preferredFramesPerSecond = 60
        view.isPaused = false
        view.enableSetNeedsDisplay = false
        view.delegate = renderer
        #if os(macOS)
        view.layer?.isOpaque = true
        #else
        view.layer.isOpaque = true
        #endif
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        return view
    }
}
