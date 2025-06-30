//
//  StartCamera.swift
//  EnterpriseSDKTester
//
//  Created by Hisham Iqbal on 13/03/2025.
//
import SwiftUI
import ARKit

struct ShowMaterialButton : View {
    @Environment(HeadViewModel.self) private var appModel
    @State var isOn = false
    
    var body: some View
    {
        Toggle("Show Scapula Material", isOn: $isOn)
            .onChange(of: isOn) { newValue in
                print("did you toggle? \(newValue)")
                
                appModel.setOcclusionMaterialToggle(value: newValue)
            }
            .toggleStyle(.button)
        .padding()
    }
}

