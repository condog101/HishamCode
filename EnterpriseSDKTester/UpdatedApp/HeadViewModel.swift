import ARKit
import SwiftUI
import RealityKit
import Observation

@Observable
@MainActor

class HeadViewModel: ObservableObject {

    private let session = ARKitSession()
    private var pixelBuffer: CVPixelBuffer? = nil
    private var cameraFrameProvider = CameraFrameProvider()
    private var worldTrackingProvider = WorldTrackingProvider()
    private var cameraInitialised = false
    private var labelledImage : Image? = nil
    private var lastDeviceAnchor : DeviceAnchor? = nil
    
    let immersiveSpaceID = "ArucoImmersiveSpace"
    enum ImmersiveSpaceState {
        case closed
        case inTransition
        case open
    }
    
    var immersiveSpaceState = ImmersiveSpaceState.closed
    
    func getPixelBuffer() -> CVPixelBuffer? {
        return pixelBuffer
    }
    
    func GetFrontImage() -> Image? {
        
        return labelledImage ?? pixelBuffer?.image
    }
    
    func CameraInitialised() -> Bool {
        return cameraInitialised
    }
    
    func GetDeviceAnchor() -> DeviceAnchor? {
        return lastDeviceAnchor
    }
//    private let imageTrackingProvider = ImageTrackingProvider(
//        referenceImages: ReferenceImage.loadReferenceImages(inGroupNamed: "Target")
//    )
//
    private var contentEntity = Entity()
    private var entityMap: [String: Entity] = [:]
    
    private var entityList : [Entity] =
    [
        Utils.GetModelEntity(.gray, SIMD3<Float>(0,0,-0.35)),
        Utils.GetModelEntity(.red, SIMD3<Float>(0.15,0,-0.35)),
        Utils.GetModelEntity(.green, SIMD3<Float>(0,0.15,-0.35)),
        Utils.GetModelEntity(.blue, SIMD3<Float>(0,0,-0.5))
    ]
    
    private var OriginalEntityList : [Entity] =
    [
        Utils.GetModelEntity(.gray, SIMD3<Float>(0,0,0)),
        Utils.GetModelEntity(.red, SIMD3<Float>(0.15,0,0)),
        Utils.GetModelEntity(.green, SIMD3<Float>(0,0.15,0)),
        Utils.GetModelEntity(.blue, SIMD3<Float>(0,0,0.15))
    ]
//
//    // MARK: - Public
//
    func GetContentEntity() -> Entity
    {
        return contentEntity
    }
    
    func setupContentEntity() -> [Entity] {
        print(entityList[0].transform.translation.debugDescription)
        
        return entityList
    }
//
    
    func HeadPoseLoop() async
    {
        guard WorldTrackingProvider.isSupported else {
            print("Can't support World Tracking?")
            return
        }
        
        do {
            #if targetEnvironment(simulator)
            try await session.run([worldTrackingProvider])
            #endif
            lastDeviceAnchor = worldTrackingProvider.queryDeviceAnchor(atTimestamp: CACurrentMediaTime())
            
//            // iterate over the entity map and reposition
//            if lastDeviceAnchor != nil && lastDeviceAnchor!.isTracked
//            {
//                for i in entityList.indices {
//                    
//                    var offsetMatrix = matrix_identity_float4x4
//                    offsetMatrix.columns.3 = SIMD4<Float>(0,0,-0.6,1)
//                    
//                    entityList[i].transform = Transform(matrix: (lastDeviceAnchor!.originFromAnchorTransform * offsetMatrix * OriginalEntityList[i].transform.matrix))
//
//                }
//
//            }
                    
        }
        catch
        {
            print(error.localizedDescription)
        }
    }
    
    func StartCameraLoop() async
    {
        // Check whether there's support for camera access; otherwise, handle this case.
        guard CameraFrameProvider.isSupported else {
            print("CameraFrameProvider is not supported.")
            
            return
        }
        
        do {
            try await session.run([cameraFrameProvider, worldTrackingProvider])
            
            // Read the video formats that the left main camera supports.
            let formats = CameraVideoFormat.supportedVideoFormats(for: .main, cameraPositions: [.left])
            
            // Find the highest resolution format.
            let highResolutionFormat = formats.max { $0.frameSize.height < $1.frameSize.height }
            
            // Request an asynchronous sequence of camera frames.
            guard let highResolutionFormat,
                  let cameraFrameUpdates = cameraFrameProvider.cameraFrameUpdates(for: highResolutionFormat)
            else {
                cameraInitialised = false
                return
            }
            
            cameraInitialised = true
            
            for await cameraFrame in cameraFrameUpdates {
                if let sample = cameraFrame.sample(for: .left) {
                    
                    // Update the `pixelBuffer` to render the frame's image.
                    pixelBuffer = sample.pixelBuffer
                    
                    DispatchQueue.main.async {

                        var poseMatrix = matrix_identity_float4x4
                        var detected = false
                        withUnsafeMutablePointer(to: &poseMatrix)
                        { poseMatPointer in
                            withUnsafeMutablePointer(to: &detected)
                            { pDetected in
                                self.labelledImage = Image(
                                    uiImage:
                                        OpenCVWrapper.toAruco(sample.pixelBuffer.uiImage!,
                                                              sample.parameters.intrinsics,
                                                              poseMatPointer, pDetected)
                                )
                            }
                        }
                        
                        if(detected){
                            print("outMarkerPose LEFT_CAM SWIFT:")
                            for row in 0..<4 { // Loop through rows
                                print("[\(poseMatrix[0][row]), \(poseMatrix[1][row]), \(poseMatrix[2][row]), \(poseMatrix[3][row])]")
                            }
                            
                            var cv_to_apple = matrix_identity_float4x4
                            cv_to_apple.columns.1.y = -1
                            cv_to_apple.columns.2.z = -1
                            
                            var worldPose = sample.parameters.extrinsics.inverse * poseMatrix
                            print("outMarkerPose InverseExtrinsic POSE SWIFT:")
                           
                            for row in 0..<4 { // Loop through rows
                                print("[\(worldPose[0][row]), \(worldPose[1][row]), \(worldPose[2][row]), \(worldPose[3][row])]")
                            }
                            
                            let debugWorldTransform = self.lastDeviceAnchor!.originFromAnchorTransform
                           
                            
                            if self.entityMap["aruco"] == nil
                            {
                                let entity = ModelEntity(mesh: .generateSphere(radius: 0.02))
                                let material = SimpleMaterial(color: .gray.withAlphaComponent(0.65), isMetallic: true)
                                entity.model?.materials = [material]
                                              
                                
                                let cylinderHeight = Float(0.075)
                                let cylRad = Float(0.01)
                                // coordinate axes
                                let xCylinder = ModelEntity(mesh: .generateCylinder(height: cylinderHeight, radius: cylRad))
                                xCylinder.setParent(entity)
                                xCylinder.transform.rotation = simd_quatf.init(angle: -Float.pi / 2, axis: [0.0, 0.0, 1.0])
                                xCylinder.transform.translation = [cylinderHeight / 2, 0, 0]
                                xCylinder.model?.materials = [SimpleMaterial(color: .red, isMetallic: false)]
                                
                                let yCylinder = ModelEntity(mesh: .generateCylinder(height: cylinderHeight, radius: cylRad))
                                yCylinder.setParent(entity)
                                yCylinder.transform.rotation = simd_quatf.init(ix:0.0, iy:0.0, iz:0.0, r:1.0)
                                yCylinder.transform.translation = [0, cylinderHeight / 2, 0]
                                yCylinder.model?.materials = [SimpleMaterial(color: .green, isMetallic: false)]
                                
                                let zCylinder = ModelEntity(mesh: .generateCylinder(height: cylinderHeight, radius: cylRad))
                                zCylinder.setParent(entity)
                                zCylinder.transform.rotation = simd_quatf.init(angle: Float.pi / 2, axis: [1.0, 0.0, 0.0])
                                zCylinder.transform.translation = [0, 0, cylinderHeight / 2]
                                zCylinder.model?.materials = [SimpleMaterial(color: .blue, isMetallic: false)]
                                
                                self.contentEntity.addChild(entity)
                                
                                self.entityMap["aruco"] = entity
                            }
                            
                            self.entityMap["aruco"]!.transform = Transform(matrix: (self.lastDeviceAnchor!.originFromAnchorTransform * worldPose))
                            
                            //self.entityList[1].transform = Transform(matrix: (self.lastDeviceAnchor!.originFromAnchorTransform * worldPose))
                            
                            
                        }
//                        let pos_string = sample.parameters.cameraPosition.description
//                        let intr_string = sample.parameters.intrinsics.debugDescription
//                        let extr_string = sample.parameters.extrinsics.debugDescription
//                        
//                        print(extr_string)
//                        print(pos_string)
                    }
                    
                }
                
            }
        }
        catch
        {
            cameraInitialised = false
            print("Failed to start ARKit tracker \(error.localizedDescription)")
        }
    }
//
//    func processImageTrackingUpdates() async {
//        print("[\(type(of: self))] [\(#function)] called")
//
//        for await update in imageTrackingProvider.anchorUpdates {
//            print("[\(type(of: self))] [\(#function)] anchorUpdates")
//
//            updateImage(update.anchor)
//
//        }
//    }
//
//    func monitorSessionEvents() async {
//        for await event in session.events {
//            switch event {
//            case .authorizationChanged(type: _, status: let status):
//                print("Authorization changed to: \(status)")
//                if status == .denied {
//                    print("Authorization status: denied")
//                }
//            case .dataProviderStateChanged(dataProviders: let providers, newState: let state, error: let error):
//                print("Data provider changed: \(providers), \(state)")
//                if let error {
//                    print("Data provider reached an error state: \(error)")
//                }
//            @unknown default:
//                fatalError("Unhandled new event type \(event)")
//            }
//        }
//    }
//
//    // MARK: - Private
//
//    private func updateImage(_ anchor: ImageAnchor) {
//        if entityMap[anchor.id] == nil {
//            let entity = ModelEntity(mesh: .generateSphere(radius: 0.05))
//            let material = UnlitMaterial(color: UIColor.blue.withAlphaComponent(0.65))
//            entity.model?.materials = [material]
//            entityMap[anchor.id] = entity
//            contentEntity.addChild(entity)
//        }
//
//        if anchor.isTracked {
//            entityMap[anchor.id]?.transform = Transform(matrix: anchor.originFromAnchorTransform)
//        }
//    }
}
