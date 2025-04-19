import ARKit
import SwiftUI
import RealityKit
import Observation
import MeshcraftKit

@Observable
@MainActor

public class HeadViewModel: ObservableObject {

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
            
                    
        }
        catch
        {
            print(error.localizedDescription)
        }
    }
    
    func LoadSpine()
    {
        if self.entityMap["spine"] == nil
        {
            let realityMesh = RealityMesh.createRealityMesh(metalDevice: MTLCreateSystemDefaultDevice()!,
                                                            fileURL: Bundle.main.url(forResource: "simplified_m_spine", withExtension: ".obj"))
            do
            {
                let mesh = try MeshResource.generate(from: [realityMesh.meshDescriptor!])
                let material = SimpleMaterial(color: .white.withAlphaComponent(0.95), isMetallic: true)
               
                let entity = ModelEntity(mesh: mesh)
                entity.model?.materials = [material]
                entity.transform = Transform.identity
                self.contentEntity.addChild(entity)
                
                self.entityMap["spine"] = entity
            }
            catch{
                print("Error: \(error)")
                return
            }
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
                            
//                            for row in 0..<4 { // Loop through rows
//                                print("[\(poseMatrix[0][row]), \(poseMatrix[1][row]), \(poseMatrix[2][row]), \(poseMatrix[3][row])]")
//                            }

                            let worldPose = sample.parameters.extrinsics.inverse * poseMatrix
                            print("outMarkerPose InverseExtrinsic POSE SWIFT:")
                           
                            for row in 0..<4 { // Loop through rows
                                print("[\(worldPose[0][row]), \(worldPose[1][row]), \(worldPose[2][row]), \(worldPose[3][row])]")
                            }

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
                            
                            self.LoadSpine()
                            
                            self.entityMap["aruco"]!.transform = Transform(matrix: (self.lastDeviceAnchor!.originFromAnchorTransform * worldPose))
                            
                            self.entityMap["spine"]!.transform = Transform(matrix: (self.lastDeviceAnchor!.originFromAnchorTransform * worldPose))
                            
                            var spineTform = self.entityMap["spine"]!.transform
                            if spineTform == Transform.identity
                            {
                                spineTform = Transform(matrix: (self.lastDeviceAnchor!.originFromAnchorTransform * worldPose))
                            }
                            else
                            {
                                let old_quat = spineTform.rotation
                                let new_matrix = self.lastDeviceAnchor!.originFromAnchorTransform * worldPose
                                let new_quat = simd_quatf(new_matrix)
                                let interp_quat = simd_slerp(old_quat, new_quat, 0.1)
                                
                                let filteredQuat = self.adaptiveLowPassQuatFilter(
                                    old: old_quat,
                                    new: new_quat,
                                    deltaTime: 0.016,
                                    cutoffFrequency: 5.0
                                )
                                
                                let old_translation : simd_float3 = spineTform.translation
                                let new_translation : simd_float3 = [new_matrix.columns.3.x, new_matrix.columns.3.y, new_matrix.columns.3.z]
////
                                let t : Float = 0.3
                                let interp_vec : simd_float3 = (1 - t) * old_translation + t * new_translation // always works
                                
                                spineTform = Transform(rotation: filteredQuat, translation: interp_vec)
                                self.entityMap["spine"]!.transform = spineTform
                            }
                            
                            
                            
//                            if spineTform == Transform.identity {
//                                self.entityMap["spine"]!.transform = Transform(matrix: (self.lastDeviceAnchor!.originFromAnchorTransform * worldPose))
//                            }
//                            else
//                            {
//                                let old_quat = spineTform.rotation
//                                
//                                var spineTformMat = self.lastDeviceAnchor!.originFromAnchorTransform * worldPose
//                                
//                                let new_quat = simd_quatf(spineTformMat)
//                                
//                                let interp_quat = simd_slerp(old_quat, new_quat, Float(0.7))
//                                
//                                self.entityMap["spine"]!.transform = Transform(scale: [1,1,1], rotation: interp_quat, translation: simd_float3(spineTformMat.columns.3))
//                                
//                            }
//                            
                    
                        }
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

    func adaptiveLowPassQuatFilter(
        old: simd_quatf,
        new: simd_quatf,
        deltaTime: Float,
        cutoffFrequency: Float
    ) -> simd_quatf {
        // Calculate smoothing factor alpha based on time delta and cutoff frequency
        let tau = 1.0 / (2 * .pi * cutoffFrequency)
        let alpha = deltaTime / (tau + deltaTime)
        
        return simd_slerp(old, new, alpha)
    }
    
}
