//
//  AppImmersiveView.swift
//  EnterpriseSDKTester
//
//  Created by Hisham Iqbal on 13/03/2025.
//
import SwiftUI
import RealityKit

struct AppImmersiveView : View
{
    @Environment(HeadViewModel.self) var model
    
    var body: some View
    {	
        RealityView {
            content in
            
            content.add(model.GetContentEntity())
                //for e in model.setupContentEntity(){ content.add(e) }
            _ = content.subscribe(to: SceneEvents.Update.self) { _ in
                Task {
                    await model.HeadPoseLoop()
                }
            }
        }
        update: { content in
            
        }
//        .task {
//            await model.HeadPoseLoop()
//        }
    }
}

#Preview {
    AppImmersiveView()
        .previewLayout(.sizeThatFits)
        .environment(HeadViewModel())
}
