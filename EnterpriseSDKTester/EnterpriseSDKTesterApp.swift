//
//  EnterpriseSDKTesterApp.swift
//  EnterpriseSDKTester
//
//  Created by Hisham Iqbal on 06/03/2025.
//

import SwiftUI

@main
struct EnterpriseSDKTesterApp: App {

    @State private var appModel = AppModel()
    @State private var headAppModel = HeadViewModel()
    
    

//    var body: some Scene {
//        WindowGroup {
//            ContentView()
//                .environmentObject(appModel)
//        }
//
//        // Define the immersive space here
//        ImmersiveSpace(id: appModel.immersiveSpaceID) {
//            EmptyView() // Minimal placeholder; functionality is handled in ContentView
//        } 
//    }
    
    init() {
        
        MarkerTrackingSystem.registerSystem()
    }
    
    var body: some Scene {
        WindowGroup {
            AppContentView()
                .environmentObject(headAppModel)
        }

        // Define the immersive space here
        ImmersiveSpace(id: headAppModel.immersiveSpaceID) {
            AppImmersiveView()
                .environment(headAppModel)
           // EmptyView()
        }
    }
}
