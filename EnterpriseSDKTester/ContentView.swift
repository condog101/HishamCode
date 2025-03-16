import SwiftUI
import RealityKit
import ARKit
import AVFoundation

struct ContentView: View {
    @EnvironmentObject var appModel: AppModel
    @State private var isStreaming = false
    //private let streamManager = YouTubeStreamManager()
    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace
    @Environment(\.openImmersiveSpace) private var openImmersiveSpace

    @State private var arkitSession = ARKitSession()
    @State private var cameraAccessStatus: String = "Checking camera access..."
    
    @State private var pos_string: String = "Position String"
    @State private var intr_string: String = "Intrinsic String"
    @State private var extr_string: String = "Extrinsic String"
    
    
    @State private var frameCount = 0
    @State private var pixelBuffer: CVPixelBuffer?
    @State private var frontImage : Image?
    @State private var isCameraRunning = false
    //@State private var videoEncoder: VideoEncoder?

    let placeholderImage = Image(systemName: "camera")

    var body: some View {
        VStack(spacing: 20) {
            // Status Indicator
//            Text(cameraAccessStatus)
//                .font(.headline)
//                .foregroundColor(cameraAccessStatus == "Frames are displaying!" ? .green : .red)
//
//            Text(pos_string).font(.headline).foregroundColor(.blue)
//            Text(intr_string).font(.headline).foregroundColor(.blue)
//            Text(extr_string).font(.headline).foregroundColor(.blue)
//            Text(OpenCVWrapper.version()).font(.headline).foregroundColor(.blue)
//            
//            // Frame count
//            Text("Frames processed: \(frameCount)")
//                .font(.subheadline)
//                .foregroundColor(.gray)

            // Display the camera frame
            let displayedImage = frontImage != nil ? frontImage! : placeholderImage
            displayedImage
                .resizable()
                .scaledToFit()
                .frame(height: 600)
                .cornerRadius(10)
                .padding()

            // Buttons
            HStack {
                Button("Test Camera") {
                    testCamera()
                }
                .padding()
                .background(isCameraRunning ? Color.gray : Color.blue)
                .foregroundColor(.white)
                .cornerRadius(10)
                .disabled(isCameraRunning)

                Button(appModel.immersiveSpaceState == .open ? "Hide Immersive Space" : "Show Immersive Space") {
                    toggleImmersiveSpace()
                }
                .padding()
                .background(Color.blue)
                .foregroundColor(.white)
                .cornerRadius(10)
            }
//            // Streaming Button
//            Button(isStreaming ? "Stop Streaming" : "Start Streaming") {
//                Task {
//                    if isStreaming {
///*                         do {
//                            try await streamManager.stopStreaming()
//                        } catch {
//                            print("Failed to stop streaming: \(error.localizedDescription)")
//                        } */
//                    } else {
///*                         do {
//                            setupVideoEncoder()
//                            try await streamManager.startStreaming()
//                        } catch {
//                            print("Failed to start streaming: \(error.localizedDescription)")
//                        } */
//                    }
//                    isStreaming.toggle()
//                }
//            }
                        .padding()
                        .background(isStreaming ? Color.red : Color.green)
                        .foregroundColor(.white)
                        .cornerRadius(10)
        }
        .padding()
        .onAppear {
            
#if targetEnvironment(simulator)
// Code for visionOS Simulator
print("Running in visionOS Simulator")
#else
// Code for actual visionOS device
print("Running on a visionOS device")
            checkCameraAccess()
            checkMicrophoneAccess()
#endif
            
          
            
        }
    }

    private func setupVideoEncoder() {
        // Create a new VideoEncoder instance
        //videoEncoder = VideoEncoder(width: 854, height: 480, frameRate: 30)
        print("[Debug] VideoEncoder initialized.")
    }

    private func sendFrameToEncoder(pixelBuffer: CVPixelBuffer) {
        guard isStreaming else {
            print("[Debug] Skipping frame as streaming is not active.")
            return
        }

//        guard let encoder = videoEncoder else {
//            print("[Error] VideoEncoder is not initialized.")
//            return
//        }

        let timestamp = CMTime(value: Int64(frameCount), timescale: 30)
        frameCount += 1

        print("[Debug] Sending frame to encoder with timestamp: \(timestamp)")
        //encoder.encode(pixelBuffer: pixelBuffer, presentationTimeStamp: timestamp)
    }

    private func checkCameraAccess() {
        if CameraFrameProvider.isSupported {
            cameraAccessStatus = "Camera access is supported!"
        } else {
            cameraAccessStatus = "Camera access is not supported."
        }
    }

    private func checkMicrophoneAccess() {
        AVCaptureDevice.requestAccess(for: .audio) { granted in
            if granted {
                print("Microphone access granted.")
            } else {
                print("Microphone access denied.")
            }
        }
    }
    
    private func testCamera() {
        guard cameraAccessStatus == "Camera access is supported!" else {
            print("Cannot start camera: access not supported.")
            return
        }

        cameraAccessStatus = "Starting camera..."
        isCameraRunning = true

        Task {
            await configureCameraAndStartFrames()
        }
    }

    private func toggleImmersiveSpace() {
        Task { @MainActor in
            switch appModel.immersiveSpaceState {
            case .open:
                print("Dismissing immersive space...")
                appModel.immersiveSpaceState = .inTransition
                await dismissImmersiveSpace()
                appModel.immersiveSpaceState = .closed

            case .closed:
                print("Opening immersive space...")
                appModel.immersiveSpaceState = .inTransition
                let result = await openImmersiveSpace(id: appModel.immersiveSpaceID)
                switch result {
                case .opened:
                    appModel.immersiveSpaceState = .open
                case .userCancelled, .error:
                    appModel.immersiveSpaceState = .closed
                @unknown default:
                    appModel.immersiveSpaceState = .closed
                }

            case .inTransition:
                print("Action ignored during transition.")
            }
        }
    }

    private func configureCameraAndStartFrames() async {
        let cameraFrameProvider = CameraFrameProvider()

        do {
            print("Starting ARKit session...")
            try await arkitSession.run([cameraFrameProvider])
            
            
            OpenCVWrapper.clearContainerData()
            
            let formats = CameraVideoFormat.supportedVideoFormats(for: .main, cameraPositions: [.left])
            guard let highResolutionFormat = formats.max(by: { $0.frameSize.height < $1.frameSize.height }),
                  let cameraFrameUpdates = cameraFrameProvider.cameraFrameUpdates(for: highResolutionFormat) else {
                print("Failed to initialize cameraFrameUpdates.")
                cameraAccessStatus = "Failed to start camera."
                isCameraRunning = false
                return
            }

            print("ARKit session started successfully.")
            cameraAccessStatus = "Frames are displaying!"

            for await frame in cameraFrameUpdates {
                
                //let intrinsics = frame.
                
                if let sample = frame.sample(for: .left) {
                    DispatchQueue.main.async {
                        pixelBuffer = sample.pixelBuffer
                        sendFrameToEncoder(pixelBuffer: sample.pixelBuffer)
                        
                        frontImage = Image(uiImage:  OpenCVWrapper.toGrayscale(sample.pixelBuffer.uiImage!, sample.parameters.intrinsics))
                        
                        
                     
                        pos_string = sample.parameters.cameraPosition.description
                        intr_string = sample.parameters.intrinsics.debugDescription
                        extr_string = sample.parameters.extrinsics.debugDescription
                    }
                    

                }
                
                
            }
        } catch {
            print("Failed to start ARKit session: \(error.localizedDescription)")
            cameraAccessStatus = "Failed to start ARKit: \(error.localizedDescription)"
            isCameraRunning = false
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(AppModel())
}
