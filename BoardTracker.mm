//
//  BoardTracker.m
//  EnterpriseSDKTester
//
//  Created by Hisham Iqbal on 28/05/2025.
//

#import "BoardTracker.h"
#include <opencv2/core.hpp>
#include <opencv2/objdetect/aruco_detector.hpp>
#include <opencv2/calib3d.hpp>
#include <opencv2/imgproc.hpp>
#include <opencv2/imgcodecs.hpp>
#include <opencv2/highgui.hpp>
#include <opencv2/aruco.hpp>
#import <opencv2/imgcodecs/ios.h>
#include <map>
#include <simd/simd.h>

// MARK: - Anonymous CPP Namespace
static cv::Mat GetRotMat(cv::Vec3d rvec)
{
    cv::Mat rmat;
    cv::Mat rvecMat = cv::Mat(rvec);
    cv::Rodrigues(rvecMat, rmat);
    
    return rmat;
}

// MARK: - Anonymous ObjC space
//-------------------------------------------------------------------------------------
// Static method
@interface UIImage (OpenCVWrapper)
- (void)convertToMat: (cv::Mat *)pMat : (bool)alphaExists;
@end

@implementation UIImage (OpenCVWrapper)

- (void)convertToMat: (cv::Mat *)pMat : (bool)alphaExists {
    if (self.imageOrientation == UIImageOrientationRight) {
        /*
         * When taking picture in portrait orientation,
         * convert UIImage to OpenCV Matrix in landscape right-side-up orientation,
         * and then rotate OpenCV Matrix to portrait orientation
         */
        UIImageToMat([UIImage imageWithCGImage:self.CGImage scale:1.0 orientation:UIImageOrientationUp], *pMat, alphaExists);
        cv::rotate(*pMat, *pMat, cv::ROTATE_90_CLOCKWISE);
    } else if (self.imageOrientation == UIImageOrientationLeft) {
        /*
         * When taking picture in portrait upside-down orientation,
         * convert UIImage to OpenCV Matrix in landscape right-side-up orientation,
         * and then rotate OpenCV Matrix to portrait upside-down orientation
         */
        UIImageToMat([UIImage imageWithCGImage:self.CGImage scale:1.0 orientation:UIImageOrientationUp], *pMat, alphaExists);
        cv::rotate(*pMat, *pMat, cv::ROTATE_90_COUNTERCLOCKWISE);
    } else {
        /*
         * When taking picture in landscape orientation,
         * convert UIImage to OpenCV Matrix directly,
         * and then ONLY rotate OpenCV Matrix for landscape left-side-up orientation
         */
        UIImageToMat(self, *pMat, alphaExists);
        if (self.imageOrientation == UIImageOrientationDown) {
            cv::rotate(*pMat, *pMat, cv::ROTATE_180);
        }
    }
}
@end

namespace TrackerData {

bool SomeName()
{
    std::vector<float> intrinsic_elements;

    if(intrinsic_elements.size() != 9) return false;

    
    simd_float3x3 int_mat = matrix_identity_float3x3;
    
    // intrinsic elements is row major
    for (int row = 0; row < 3; row++) {
        for (int col = 0; col < 3; col++) {
            int_mat.columns[col][row] = intrinsic_elements[row * 3 + col];
        }
    }
    
    return true;
}



}

// MARK: - CPP Tracker Implementation
struct TrackerImpl {
public:
    simd_float3x3 intrinsic;
    cv::Mat cvIntrinsicMat;
    std::map<std::string, simd_float4x4> trackerPoseMap;
    std::map<std::string, cv::Ptr<cv::aruco::Board>> trackerBoardMap;
    
    cv::aruco::Dictionary dictionary;
    cv::aruco::ArucoDetector detector;

    TrackerImpl(simd_float3x3 intrinsic,
                int arucoDictID)
    {
        this->intrinsic = intrinsic;

        // Create OpenCV Mat for camera matrix (3x3 float type)
        this->cvIntrinsicMat = cv::Mat(3, 3, CV_32F);
            
        // Convert simd_float3x3 to cv::Mat using double for-loop
        for (int i = 0; i < 3; i++) {
            for (int j = 0; j < 3; j++) {
                // Note the transposition: simdMatrix is column-major, cv::Mat is row-major
                this->cvIntrinsicMat.at<float>(i, j) = this->intrinsic
                    .columns[i][j];
            }
        }

        this->dictionary = cv::aruco::getPredefinedDictionary(cv::aruco::DICT_6X6_50);
        std::cout << "cv dictionary: " << cv::aruco::DICT_6X6_50 << ", my cast is: " << static_cast<cv::aruco::PredefinedDictionaryType>(arucoDictID) << "\n";
        
        this->detector = cv::aruco::ArucoDetector(dictionary,
                                                  cv::aruco::DetectorParameters());
    }
    
    void RequestPose(const std::string& name, simd_float4x4& out_pose)
    {
        auto it = this->trackerPoseMap.find(name);
        
        if (it != this->trackerPoseMap.end()) {
            out_pose = it->second;

        } else {
            out_pose = matrix_identity_float4x4;
        }
    }
    
    void AddTrackableBody(std::string name,
                          std::vector<std::vector<simd_float3>> marker_corners,
                          std::vector<int> marker_ids,
                          int marker_count)
    {
        using namespace std;
        
        this->trackerPoseMap.insert({name, matrix_identity_float4x4});
        
        size_t totalCornersLen = 0;
        for (const auto& cornerSet : marker_corners) {
            totalCornersLen += cornerSet.size();
        }
        
        assert(marker_ids.size() == marker_count && marker_count == (totalCornersLen / 4));
        
        vector<vector<cv::Point3f>> objPoints;
        
        for (auto const& simdMarkerCorners: marker_corners)
        {
            std::vector<cv::Point3f> cvMarkerCorners;
            
            for (auto const& entry: simdMarkerCorners)
            {
                cvMarkerCorners
                    .emplace_back(cv::Point3f(entry[0], entry[1], entry[2]));
            }
            
            objPoints.emplace_back(cvMarkerCorners);
        }
        
        cv::Ptr<cv::aruco::Board> board =  cv::makePtr<cv::aruco::Board>(objPoints,
                                                  this->dictionary,
                                                  marker_ids);
        
        this->trackerBoardMap.insert({name, board});
    }
    
    cv::Mat ProcessLatestImage(cv::Mat& latestRGBFrame)
    {
        cv::Mat annotate = latestRGBFrame.clone();
       
        if (annotate.channels() == 4) {
            cv::cvtColor(annotate, annotate, cv::COLOR_RGBA2RGB);
        }
       
        cv::Mat gray, gray_half;
        cv::cvtColor(annotate, gray, cv::COLOR_RGB2GRAY);
       
        float sf = 3/2.0f;
        sf = 1.0f;
        cv::resize(gray, gray_half, cv::Size(), 1/sf, 1/sf, cv::INTER_AREA);
       
        std::vector<int> ids;
        std::vector<std::vector<cv::Point2f>> corners, reject;
       
        detector.detectMarkers(gray_half, corners, ids, reject);

        for (int i = 0; i < corners.size(); i++) {
            for (int n = 0; n < corners[i].size(); n++) {
                corners[i][n].x *= sf;
                corners[i][n].y *= sf;
            }
        }
       
        for (auto const& [key, board]: this->trackerBoardMap)
        {
            // No Aruco detected
            if(ids.empty())
            {
                this->trackerPoseMap[key] = matrix_identity_float4x4;
                //std:: cout << "No Aruco markers detected for board: " << key << "\n";
                continue;
            }
           
            cv::Vec3d rvec, tvec;
            int nMarkersBoard = cv::aruco::estimatePoseBoard(corners,
                                                             ids,
                                                             board,
                                                             this->cvIntrinsicMat,
                                                             cv::Mat(),
                                                             rvec,
                                                             tvec);
           
            if (nMarkersBoard < 1)
            {
                // but not the aruco we wanted
                this->trackerPoseMap[key] = matrix_identity_float4x4;
                continue;
            }
           
            cv::Mat bgr_mat = annotate.clone();
           
            cv::drawFrameAxes(bgr_mat,
                              this->cvIntrinsicMat,
                              cv::Mat(),
                              rvec,
                              tvec,
                              0.15,
                              2);
           
            cv::aruco::drawDetectedMarkers(bgr_mat, corners, ids);
            simd_float4x4 tformMat = matrix_identity_float4x4;
           
            cv::Mat rmat; rmat = GetRotMat(rvec);
             
            tformMat.columns[0] = simd_make_float4(rmat.at<double>(0,0),
                                                   rmat.at<double>(1,0),
                                                   rmat.at<double>(2,0),
                                                   0.0);
             
            tformMat.columns[1] = simd_make_float4(rmat.at<double>(0,1),
                                                   rmat.at<double>(1,1),
                                                   rmat.at<double>(2,1),
                                                   0.0);
             
            tformMat.columns[2] = simd_make_float4(rmat.at<double>(0,2),
                                                   rmat.at<double>(1,2),
                                                   rmat.at<double>(2,2),
                                                   0.0);
             
            tformMat.columns[3] = simd_make_float4((float)tvec[0],
                                                   (float)tvec[1],
                                                   (float)tvec[2],
                                                   1.0);

            // before returning to Apple space, convert back to rgb
            //cv::cvtColor(bgr_mat, annotate, cv::COLOR_BGR2RGB);
            annotate = bgr_mat;
            this->trackerPoseMap[key] = tformMat;
        }
   
        return annotate;
    }
    
    
};

// MARK: - ObjC code
@implementation BoardTracker

- (nonnull id)init:(simd_float3x3)intrinsicMat { 
    self = [super init];
    
    self.trackerImpl = new TrackerImpl(intrinsicMat, 0);
    
    self.trackerImpl->AddTrackableBody("Trapezoid",
                                       {
         {
             simd_make_float3(0.045, 0.014835, 0.045),
             simd_make_float3(0.045, 0.014835, 0.005),
             simd_make_float3(0.005, 0.014835, 0.005),
             simd_make_float3(0.005, 0.014835, 0.045)
         },

        {
            simd_make_float3(0.004999, 0.018416, -0.003776),
            simd_make_float3(0.044999, 0.018416, -0.003776),
            simd_make_float3(0.044999, 0.04670, -0.03206),
            simd_make_float3(0.004999, 0.04670, -0.03206)
        },

        {
            simd_make_float3(-0.003536, 0.018176, 0.045),
            simd_make_float3(-0.003536, 0.018176, 0.005),
            simd_make_float3(-0.03182, 0.04646, 0.005),
            simd_make_float3(-0.03182, 0.04646, 0.045)
        },

        {
            simd_make_float3(0.044805, 0.01816, 0.053536),
            simd_make_float3(0.004805, 0.01816, 0.053536),
            simd_make_float3(0.004805, 0.04646, 0.08182),
            simd_make_float3(0.044805, 0.04646, 0.08182)
        },

        {
            simd_make_float3(0.053341, 0.018176, 0.005),
            simd_make_float3(0.053341, 0.018176, 0.045),
            simd_make_float3(0.081625, 0.04646, 0.045),
            simd_make_float3(0.081625, 0.04646, 0.005)
        },
    },
    {
        0, 2, 3, 4, 5
    },
        5);
    
    return self;
}

- (UIImage *)processLatestFrame : (nonnull UIImage *)image 
{
    cv::Mat mat;
    [image convertToMat: &mat :false];
    
    cv::Mat annotated = self.trackerImpl->ProcessLatestImage(mat);
    
    UIImage *retImg = MatToUIImage(annotated);

    return retImg;
}
// Define the equality operator for simd_float4x4
// This compares each element.
// Make sure this is in the correct namespace if simd_float4x4 is in one.
inline bool operator==(const simd_float4x4& lhs, const simd_float4x4& rhs) {
    // Perform element-wise comparison.
    // simd_float4x4 is effectively an array of 4 SIMD4<Float> columns.
    // Or you might access elements as m[row][column] depending on its C++ mapping.
    // The underlying SIMD library likely provides a vectorized way to do this.

    // A common way to do element-wise comparison for SIMD vectors is:
    return simd_all(lhs.columns[0] == rhs.columns[0]) &&
           simd_all(lhs.columns[1] == rhs.columns[1]) &&
           simd_all(lhs.columns[2] == rhs.columns[2]) &&
           simd_all(lhs.columns[3] == rhs.columns[3]);
}

// You might also want to define operator!=
inline bool operator!=(const simd_float4x4& lhs, const simd_float4x4& rhs) {
    return !(lhs == rhs);
}
- (void)RequestPose:(nonnull NSString *)key :(nonnull simd_float4x4 *)outMarkerPose :(nonnull bool *)detected
{
    self.trackerImpl->RequestPose(std::string([key UTF8String]), *(outMarkerPose));
    
    
    if( *(outMarkerPose) == matrix_identity_float4x4) { *(detected) = false; }
    else { *(detected) = true; }
    
}


@end


