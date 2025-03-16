//
//  Extensions.swift
//  EnterpriseSDKTester
//
//  Created by Hisham Iqbal on 13/03/2025.
//
import AVFoundation
import SwiftUI
import RealityFoundation

extension CVPixelBuffer {
    var image: Image? {
        let ciImage = CIImage(cvPixelBuffer: self)
        let context = CIContext(options: nil)
        guard let cgImage = context.createCGImage(ciImage, from: ciImage.extent) else {
            return nil
        }
        let uiImage = UIImage(cgImage: cgImage)
        return Image(uiImage: uiImage)
    }

    var uiImage : UIImage? {
        
        let ciImage = CIImage(cvPixelBuffer: self)
        let context = CIContext(options: nil)
        guard let cgImage = context.createCGImage(ciImage, from: ciImage.extent) else {
            return nil
        }
        let uiImage = UIImage(cgImage: cgImage)
        return uiImage

    }

}

class Utils
{
    static func GenTform(_ vector : SIMD3<Float>) -> Transform
    {
        return Transform(matrix: simd_float4x4.init(SIMD4<Float>(1,0,0,0), SIMD4<Float>(0,1,0,0), SIMD4<Float>(0,0,1,0), SIMD4<Float>(vector.x, vector.y, vector.z , 1)))
    }

    static func GetModelEntity(_ modelColor : UIColor, _ vector : SIMD3<Float>) -> ModelEntity
    {
        let entity = ModelEntity(
            mesh: .generateSphere(radius: 0.05),
            materials: [SimpleMaterial(color: modelColor, isMetallic: false)]
            )
        
        entity.transform = GenTform(vector)

        return entity
    }
}
