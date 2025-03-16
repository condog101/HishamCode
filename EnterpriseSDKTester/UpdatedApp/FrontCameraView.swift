//
//  FrontCameraView.swift
//  EnterpriseSDKTester
//
//  Created by Hisham Iqbal on 13/03/2025.
//

import SwiftUI
import RealityKit

struct FrontCameraView: View {

    @Environment(HeadViewModel.self) var appModel
    
    let placeholderImage = Image(systemName: "camera")
    
    var body: some View {
        let image = appModel.GetFrontImage() ?? placeholderImage
        
        image.resizable()
            .scaledToFit()
            .frame(width: 1024)
            .task {
                
            }

    }
}

#Preview {
    FrontCameraView()
        .previewLayout(.sizeThatFits)

        .environment(HeadViewModel())
}
