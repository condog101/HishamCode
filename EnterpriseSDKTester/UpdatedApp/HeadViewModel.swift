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
    
    private var occlusionMaterialTog : Bool = false
    
    var ArucoTrackerDLL : BoardTracker? = nil
    
    let immersiveSpaceID = "ArucoImmersiveSpace"
    enum ImmersiveSpaceState {
        case closed
        case inTransition
        case open
    }
    
    var immersiveSpaceState = ImmersiveSpaceState.closed
    
    func setOcclusionMaterialToggle(value : Bool)
    {
        self.occlusionMaterialTog = value
        print("App model set to \(self.occlusionMaterialTog)")
        updateScapulaMaterial()
    }
    
    
    func updateScapulaMaterial() {
        guard let spine = self.entityMap["spine"] else { return }
        
        // Recursively find the boneEntity under spine
        if let boneEntity = spine.findEntity(named: "bone") as? ModelEntity {
            let boneColor = SimpleMaterial.Color(red: 0.960, green: 0.925, blue: 0.760, alpha: 0.05)
            let boneMaterial = SimpleMaterial(color: boneColor, isMetallic: false)
            let occlusionMaterial = OcclusionMaterial()
            
            boneEntity.model?.materials = self.occlusionMaterialTog ? [boneMaterial] : [occlusionMaterial]
        }
    }
    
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
            let arucoMesh = RealityMesh.createRealityMesh(metalDevice: MTLCreateSystemDefaultDevice()!,
                                                          fileURL: Bundle.main.url(forResource: "trapezoid_mm", withExtension: ".obj"))
            
            let scapulaMesh = RealityMesh.createRealityMesh(metalDevice: MTLCreateSystemDefaultDevice()!,
                                                            fileURL: Bundle.main.url(forResource: "shoulder_display_m", withExtension: ".obj"))
            
            let scapulaScrew = RealityMesh.createRealityMesh(metalDevice: MTLCreateSystemDefaultDevice()!,
                                                            fileURL: Bundle.main.url(forResource: "shoulderScrew", withExtension: ".obj"))
                                                            //fileURL: Bundle.main.url(forResource: "trapezoid_mm", withExtension: ".obj"))
            do
            {
                let boneColor = SimpleMaterial.Color.init(red: 0.960,
                                                      green: 0.925,
                                                      blue: 0.760,
                                                          alpha: 0.05)
                
               let arucoColor = SimpleMaterial.Color.init(red: 0.820,
                                                      green: 0,
                                                      blue: 0.803,
                                                      alpha: 0.65)
                
                let boneMesh = try MeshResource.generate(from: [scapulaMesh.meshDescriptor!])
                let boneMaterial = SimpleMaterial(color: boneColor, isMetallic: false)
                let occlusionMaterial = OcclusionMaterial()
                
                let boneEntity = ModelEntity(mesh: boneMesh)
                
                boneEntity.model?.materials = self.occlusionMaterialTog ? [boneMaterial] : [occlusionMaterial]
                boneEntity.name = "bone"
                
                let screwColor = SimpleMaterial.Color.init(red: 0.820,
                                                           green: 0,
                                                           blue: 0.01,
                                                           alpha: 0.35)
                
                let screwResourceMesh = try MeshResource.generate(from: [scapulaScrew.meshDescriptor!])
                
               
                
                let screwMaterial = SimpleMaterial(color: screwColor, isMetallic: false)
                let screwEntity = ModelEntity(mesh: screwResourceMesh)
                screwEntity.model?.materials = [screwMaterial]
                screwEntity.transform = Transform.identity
                
                let offset_mat = simd_float4x4(columns:
                    (
                        [1,0,0,0],
                        [0,0,1,0],
                        [0,-1,0,0],
                        [0,-0.25,0, 1]
                    )
                )
                
                boneEntity.transform = Transform.identity //= Transform.init(matrix: offset_mat)
                //boneEntity.addChild(screwEntity)
                
                let arucoMesh = try MeshResource.generate(from: [arucoMesh.meshDescriptor!])
                let arucoMaterial = SimpleMaterial(color: arucoColor, isMetallic: false)
                
                let arucoEntity = ModelEntity(mesh: arucoMesh)
                arucoEntity.model?.materials = [arucoMaterial]
                arucoEntity.transform = Transform.identity
                
                arucoEntity.addChild(boneEntity)
                arucoEntity.addChild(screwEntity)
                
                self.contentEntity.addChild(arucoEntity)
                
                self.entityMap["spine"] = arucoEntity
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

                    // initial input
                    if (self.ArucoTrackerDLL == nil)
                    {
                        self.ArucoTrackerDLL = BoardTracker(sample.parameters.intrinsics)
                    }
                    
                    // Update the `pixelBuffer` to render the frame's image.
                    pixelBuffer = sample.pixelBuffer
                    
                    DispatchQueue.main.async {

                        var poseMatrix = matrix_identity_float4x4
                        var detected = false
                        
//                        withUnsafeMutablePointer(to: &poseMatrix)
//                        { poseMatPointer in
//                            withUnsafeMutablePointer(to: &detected)
//                            { pDetected in
//                                self.labelledImage = Image(
//                                    uiImage:
//                                        OpenCVWrapper.toAruco(sample.pixelBuffer.uiImage!,
//                                                              sample.parameters.intrinsics,
//                                                              poseMatPointer, pDetected)
//                                )
//                            }
//                        }
                        
                        withUnsafeMutablePointer(to: &poseMatrix)
                        { poseMatPointer in
                            withUnsafeMutablePointer(to: &detected)
                            { pDetected in
                                self.labelledImage = Image(uiImage:
                                                            self.ArucoTrackerDLL!.processLatestFrame(sample.pixelBuffer.uiImage!))
                                
                                self.ArucoTrackerDLL!.requestPose("Trapezoid", poseMatPointer, pDetected)
                            }
                        }
                        
                        if(!detected)
                        {
                            for str in ["aruco", "spine"]
                            {
                                // not detected?
                                guard let model = self.entityMap[str] as? ModelEntity else { continue }
                                model.isEnabled = false
                            }
                        }
                        
                        if(detected){
                            //print("outMarkerPose LEFT_CAM SWIFT:")
                            
//                            for row in 0..<4 { // Loop through rows
//                                print("[\(poseMatrix[0][row]), \(poseMatrix[1][row]), \(poseMatrix[2][row]), \(poseMatrix[3][row])]")
//                            }
                            
                            for str in ["aruco", "spine"]
                            {
                                // not detected?
                                guard let model = self.entityMap[str] as? ModelEntity else { continue }
                                model.isEnabled = true
                            }

                            let worldPose = sample.parameters.extrinsics.inverse * poseMatrix


//                            if self.entityMap["aruco"] == nil
//                            {
//                                let entity = ModelEntity(mesh: .generateSphere(radius: 0.02))
//                                let material = SimpleMaterial(color: .gray.withAlphaComponent(0.65), isMetallic: true)
//                                entity.model?.materials = [material]
//                                              
//                                
//                                let cylinderHeight = Float(0.075)
//                                let cylRad = Float(0.01)
//                                // coordinate axes
//                                let xCylinder = ModelEntity(mesh: .generateCylinder(height: cylinderHeight, radius: cylRad))
//                                xCylinder.setParent(entity)
//                                xCylinder.transform.rotation = simd_quatf.init(angle: -Float.pi / 2, axis: [0.0, 0.0, 1.0])
//                                xCylinder.transform.translation = [cylinderHeight / 2, 0, 0]
//                                xCylinder.model?.materials = [SimpleMaterial(color: .red, isMetallic: false)]
//                                
//                                let yCylinder = ModelEntity(mesh: .generateCylinder(height: cylinderHeight, radius: cylRad))
//                                yCylinder.setParent(entity)
//                                yCylinder.transform.rotation = simd_quatf.init(ix:0.0, iy:0.0, iz:0.0, r:1.0)
//                                yCylinder.transform.translation = [0, cylinderHeight / 2, 0]
//                                yCylinder.model?.materials = [SimpleMaterial(color: .green, isMetallic: false)]
//                                
//                                let zCylinder = ModelEntity(mesh: .generateCylinder(height: cylinderHeight, radius: cylRad))
//                                zCylinder.setParent(entity)
//                                zCylinder.transform.rotation = simd_quatf.init(angle: Float.pi / 2, axis: [1.0, 0.0, 0.0])
//                                zCylinder.transform.translation = [0, 0, cylinderHeight / 2]
//                                zCylinder.model?.materials = [SimpleMaterial(color: .blue, isMetallic: false)]
//                                
//                                self.contentEntity.addChild(entity)
//                                
//                                self.entityMap["aruco"] = entity
//                                
//                            }
                            
                            self.LoadSpine()
                            
//                            self.entityMap["aruco"]!.transform = Transform(matrix: (self.lastDeviceAnchor!.originFromAnchorTransform * worldPose))
//                            
//                            var offset_mat = simd_float4x4(columns:
//                                (
//                                    [1,0,0,0],
//                                   [0,0,1,0],
//                                    [0,-1,0,0],
//                                    // [0,0,-1,0],
//                                  //  [0,1,0,0],
//                                    [0,-0.25,0, 1]
//                                )
//                            )
                            
//                            self.entityMap["spine"]!.transform = Transform(matrix: (self.lastDeviceAnchor!.originFromAnchorTransform * worldPose * offset_mat))
//
                            if self.lastDeviceAnchor == nil { return }
                            
                            var spineTform = self.entityMap["spine"]!.transform
                            if spineTform == Transform.identity
                            {
                                
                                
                                let initMatrix = self.lastDeviceAnchor!.originFromAnchorTransform * worldPose //  * offset_mat
                                spineTform = Transform(matrix: initMatrix)
                                self.entityMap["spine"]!.transform = spineTform
                                return
                            }
                            else
                            {
                                let old_quat = spineTform.rotation
                                
                                let new_matrix = self.lastDeviceAnchor!.originFromAnchorTransform * worldPose // * offset_mat
                                let new_quat = simd_quatf(new_matrix)
                                //let interp_quat = simd_slerp(old_quat, new_quat, 0.1)
                                
                                let filteredQuat = self.adaptiveLowPassQuatFilter(
                                    old: old_quat,
                                    new: new_quat,
                                    deltaTime: 0.016,
                                    cutoffFrequency: 5.0
                                )
                                
                                let old_translation : simd_float3 = spineTform.translation
                                let new_translation : simd_float3 = [new_matrix.columns.3.x, new_matrix.columns.3.y, new_matrix.columns.3.z]
////
                                var filteredTranslation = self.adaptiveLowPassVectorFilter(
                                    old: old_translation,
                                    new: new_translation,
                                    deltaTime: 0.016,
                                    cutoffFrequency: 5.0
                                )
                                
                                let delta = distance(old_translation, new_translation)
                                if delta > 0.2 {
                                    filteredTranslation = new_translation
                                }
                                
                                spineTform = Transform(rotation: filteredQuat, translation: filteredTranslation)
                                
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
    
    func adaptiveLowPassVectorFilter(
        old: simd_float3,
        new: simd_float3,
        deltaTime: Float,
        cutoffFrequency: Float
    ) -> simd_float3 {
        let tau = 1.0 / (2 * .pi * cutoffFrequency)
        let alpha = deltaTime / (tau + deltaTime)
        return old + alpha * (new - old)
    }
}
