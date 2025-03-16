//
//  StartCamera.swift
//  EnterpriseSDKTester
//
//  Created by Hisham Iqbal on 13/03/2025.
//
import SwiftUI
import ARKit

struct StartCameraButton : View {
    @Environment(HeadViewModel.self) private var appModel

    var body: some View
    {
        Button("Initialise Camera")
        {
            Task { await appModel.StartCameraLoop() }
        }
        .padding()
        .disabled(appModel.CameraInitialised())
    }
}

