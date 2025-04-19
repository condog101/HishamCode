//
//  MarkerTrackingSystem.swift
//  EnterpriseSDKTester
//
//  Created by Hisham Iqbal on 16/03/2025.
//

import RealityKit
import SwiftUI
import ARKit
import Dispatch

/// A system that moves entities to the device's transform each time the scene rerenders.
public struct MarkerTrackingSystem: System {
    public init(scene: RealityKit.Scene) {
        
    }
    
    @State
    var appModel : HeadViewModel?
    
    static let query = EntityQuery(where: .has(MarkerTrackingComponent.self))
    
    private let arkitSession = ARKitSession()
    private let worldTrackingProvider = WorldTrackingProvider()
    private var cameraFrameProvider = CameraFrameProvider()
    
    @State
    private var lastCameraCaptureTime : CFTimeInterval? = nil
    
    private static var cameraInitialised = false
    
    /// See here for mutex strategy: https://stackoverflow.com/questions/46169519/mutex-alternatives-in-swift
    /// `semaphore.wait()` use wait before using the resource:
    /// use the resource
    /// `semaphore.signal()` and after using release it
    /// Do this in each thread
    
    let semaphore = DispatchSemaphore(value: 1)

    public init(scene: RealityKit.Scene, _ model: HeadViewModel) {
        runSession()
        self.appModel = model
    }
    
    public func SetAppModel(_ model: HeadViewModel) {
        self.appModel = model
    }
    
    func runSession() {
        Task {
            try await arkitSession.run([cameraFrameProvider, worldTrackingProvider])
            
            // Read the video formats that the left main camera supports.
            let formats = CameraVideoFormat.supportedVideoFormats(for: .main, cameraPositions: [.left])
            
            // Find the highest resolution format.
            let highResolutionFormat = formats.max { $0.frameSize.height < $1.frameSize.height }
            
            // Request an asynchronous sequence of camera frames.
            guard let highResolutionFormat,
                  let cameraFrameUpdates = cameraFrameProvider.cameraFrameUpdates(for: highResolutionFormat)
            else {
                MarkerTrackingSystem.cameraInitialised = false
                return
            }
        }
    }
    
    func defineCameraLoop()
    {
        // Read the video formats that the left main camera supports.
        let formats = CameraVideoFormat.supportedVideoFormats(for: .main, cameraPositions: [.left])
        
        // Find the highest resolution format.
        let highResolutionFormat = formats.max { $0.frameSize.height < $1.frameSize.height }
        
        // Request an asynchronous sequence of camera frames.
        guard let highResolutionFormat,
              let cameraFrameUpdates = cameraFrameProvider.cameraFrameUpdates(for: highResolutionFormat)
        else {
            MarkerTrackingSystem.cameraInitialised = false
            return
        }
        
        MarkerTrackingSystem.cameraInitialised = true
        
        Task
        {
            for await cameraFrame in cameraFrameUpdates {
                if let sample = cameraFrame.sample(for: .left) {
                    
                    
                    if lastCameraCaptureTime == nil
                    {
                        self.lastCameraCaptureTime = sample.parameters.captureTimestamp
                    }
                    else
                    {
                        let duration = sample.parameters.captureTimestamp - self.lastCameraCaptureTime!
                        let camera_cap_fps = 1.0 / duration
                    }
                    
                    /// pass in camera sample to marker detection code?
                }
                
            }
        }
    }
    
    public func update(context: SceneUpdateContext) {
        // Check whether the world-tracking provider is running.
        guard worldTrackingProvider.state == .running else { return }
        guard cameraFrameProvider.state == .running else { return }
        
        // Query the device anchor at the current time.
        guard let deviceAnchor = worldTrackingProvider.queryDeviceAnchor(atTimestamp: CACurrentMediaTime()) else { return }
        
        // Find the transform of the device.
        let deviceTransform = Transform(matrix: deviceAnchor.originFromAnchorTransform)
    
        // Iterate through each entity in the scene containing `FollowComponent`.
        let entities = context.entities(matching: Self.query, updatingSystemWhen: .rendering)
        
        for entity in entities {
            // Move the entity to the device's transform.
            entity.move(to: deviceTransform, relativeTo: entity.parent, duration: 1.2, timingFunction: .easeInOut)
        }
    }
}

