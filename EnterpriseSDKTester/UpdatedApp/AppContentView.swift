//
//  AppContentView.swift
//  EnterpriseSDKTester
//
//  Created by Hisham Iqbal on 13/03/2025.
//

import SwiftUI
import RealityKit

struct AppContentView: View {
    @Environment(HeadViewModel.self) var appModel
    
    var body: some View {
        VStack {
            Text("Main camera access is only available in an immersive space.")
            
            if appModel.immersiveSpaceState == .open {
                FrontCameraView()
            } else {
                Image(systemName: "arrow.triangle.2.circlepath.camera.fill")
                    .resizable()
               
                    .frame(width: 400, height: 300)
            }
            
            VStack{
                HStack{
                    StartCameraButton()
                    LaunchImmersiveButton()
                    
                }
                ShowMaterialButton()
            }
            
        }
        .padding()
        .onAppear()
        {
            print(OpenCVWrapper.version())
        }
    }
}

#Preview(windowStyle: .automatic) {
    AppContentView()
        .environment(HeadViewModel())
}
