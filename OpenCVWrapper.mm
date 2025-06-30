//
//  OpenCVWrapper.m
//  EnterpriseSDKTester
//
//  Created by Hisham Iqbal on 08/03/2025.
//
#import <opencv2/opencv.hpp>
#import <opencv2/imgcodecs/ios.h>
#import <opencv2/objdetect/aruco_detector.hpp>
#import "OpenCVWrapper.h"
#import <vector>
#import <iostream>
#import <Foundation/Foundation.h>
#include <opencv2/imgcodecs.hpp>

static cv::Mat GetRotMat(cv::Vec3d rvec)
{
    cv::Mat rmat;
    cv::Mat rvecMat = cv::Mat(rvec);
    cv::Rodrigues(rvecMat, rmat);
    
//    std::cout << "Elements of cv::Vec3d:" << std::endl;
//    for (int i = 0; i < 3; i++) {
//        std::cout << "Element " << i << ": " << rvec[i] << std::endl; // Access using []
//    }
//
//    std::cout << "Elements of cv::Mat:" << std::endl;
//    for (int row = 0; row < rmat.rows; row++) {
//        for (int col = 0; col < rmat.cols; col++) {
//            std::cout << "Element at (" << row << ", " << col << "): "
//                      << rmat.at<double>(row, col) << std::endl; // Access with .at<type>(row, col)
//        }
//    }
    
    return rmat;
}

static void saveCVMatToDocs(cv::Mat mat, bool unlabelled=true)
{
    // Get the documents directory
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *documentsDirectory = [paths firstObject];
    // Append file name
    NSDate *date = [NSDate date];
    NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
    [formatter setDateFormat:@"hh-mm-ss-SSS"];

    NSMutableString *timeString = [formatter stringFromDate:date];
    NSString *finalTimeString = [timeString stringByAppendingString: unlabelled ? @"_RAW.png" : @"_LABEL.png"];
    
    NSString *filePath = [documentsDirectory stringByAppendingPathComponent:finalTimeString];
    std::string outputPath = std::string([filePath UTF8String]);
    std::cout << outputPath << std::endl;
    
    bool success = cv::imwrite(outputPath, mat);

    std::cout << "Image write was success? " << success << std::endl;
    
}

static std::string formatPose(const cv::Vec3d vec, const std::string label) {
    std::ostringstream vecStream;
        
    vecStream << std::fixed << std::setprecision(3)
               << label << ": [" << vec[0] << ", "
               << vec[1] << ", " << vec[2] << "]";

    std::string vec_text = vecStream.str();

    return vec_text;
}

static cv::Mat detectArucoMarkers(const cv::Mat& mat, simd_float3x3 intrinsicMat, simd_float4x4* outputPose, bool* detected)
{
    *outputPose = matrix_identity_float4x4;
    *(detected) = false;
    std::vector<int> markerIds;
    std::vector<std::vector<cv::Point2f>> markerCorners, rejectedCandidates;
    
    cv::aruco::DetectorParameters detectorParams = cv::aruco::DetectorParameters();
    cv::aruco::Dictionary dictionary = cv::aruco::getPredefinedDictionary(cv::aruco::DICT_6X6_100);
    cv::aruco::ArucoDetector detector(dictionary, detectorParams);

    
    cv::Mat output = mat.clone();
    
    if (output.channels() == 4)
    {
        cv::cvtColor(output, output, cv::COLOR_RGBA2RGB);
    }
    
//    // save
//    {
//        cv::Mat bgr_mat;
//        cv::cvtColor(output, bgr_mat, cv::COLOR_RGBA2BGR);
//        //cv::Mat half_size;
//        //cv::resize(bgr_mat, half_size, cv::Size(bgr_mat.cols / 2, bgr_mat.rows / 2), 0, 0, cv::INTER_AREA);
//        saveCVMatToDocs(bgr_mat, true);
//    }
    
    
    cv::Mat gray;
    cv::cvtColor(output, gray, cv::COLOR_RGB2GRAY);
    detector.detectMarkers(gray, markerCorners, markerIds, rejectedCandidates);
    
    float markerLength = 0.04; // m
        
    int font = cv::FONT_HERSHEY_SIMPLEX;
    double font_scale = 1.0;
    int text_thickness = 2;
    int side_margin = 10;
    int text_y = 50;
    
    cv::Mat objPoints(4, 1, CV_32FC3);
    objPoints.ptr<cv::Vec3f>(0)[0] = cv::Vec3f(-markerLength/2.f, markerLength/2.f, 0);
    objPoints.ptr<cv::Vec3f>(0)[1] = cv::Vec3f(markerLength/2.f, markerLength/2.f, 0);
    objPoints.ptr<cv::Vec3f>(0)[2] = cv::Vec3f(markerLength/2.f, -markerLength/2.f, 0);
    objPoints.ptr<cv::Vec3f>(0)[3] = cv::Vec3f(-markerLength/2.f, -markerLength/2.f, 0);
    
    size_t nMarkers = markerCorners.size();
    std::vector<cv::Vec3d> rvecs(nMarkers), tvecs(nMarkers);
    
    
    // Create OpenCV Mat for camera matrix (3x3 float type)
    cv::Mat camMatrix(3, 3, CV_32F);
    
    // Convert simd_float3x3 to cv::Mat using double for-loop
    for (int i = 0; i < 3; i++) {
        for (int j = 0; j < 3; j++) {
            // Note the transposition: simdMatrix is column-major, cv::Mat is row-major
            camMatrix.at<float>(i, j) = intrinsicMat.columns[i][j];
        }
    }
    
    if(!markerIds.empty())
    {
        cv::Mat bgr_mat;
        cv::cvtColor(output, bgr_mat, cv::COLOR_RGBA2BGR);
        //saveCVMatToDocs(bgr_mat);
        
        // Calculate pose for each marker
        for (size_t i = 0; i < nMarkers; i++) {
            cv::solvePnP(objPoints, markerCorners.at(i), camMatrix, cv::Mat(), rvecs.at(i), tvecs.at(i));
            
            if (markerIds[i] != 0) { continue; }

            *(detected) = true;
            simd_float4x4 tformMat = matrix_identity_float4x4;

            cv::Mat rmat;
            auto vec = rvecs[i];
            rmat = GetRotMat(vec);
            
            tformMat.columns[0] = simd_make_float4(rmat.at<double>(0,0), rmat.at<double>(1,0), rmat.at<double>(2,0), 0.0);
            tformMat.columns[1] = simd_make_float4(rmat.at<double>(0,1), rmat.at<double>(1,1), rmat.at<double>(2,1), 0.0);
            tformMat.columns[2] = simd_make_float4(rmat.at<double>(0,2), rmat.at<double>(1,2), rmat.at<double>(2,2), 0.0);
            tformMat.columns[3] = simd_make_float4((float)tvecs[i][0], (float)tvecs[i][1], (float)tvecs[i][2], 1.0);
            *(outputPose) = tformMat;
        
                
        }
        
        cv::aruco::drawDetectedMarkers(output, markerCorners, markerIds);
        
        // before labelling, put it into bgr?
        cv::cvtColor(output, bgr_mat, cv::COLOR_RGBA2BGR);
        
        for(unsigned int i = 0; i < markerIds.size(); i++)
        {
            cv::drawFrameAxes(bgr_mat, camMatrix, cv::Mat(), rvecs[i], tvecs[i], markerLength * 1.5f, 2);
            
            std::string label = formatPose(rvecs[i], "rvec");
            cv::putText(bgr_mat, label, cv::Point(side_margin, text_y), font, font_scale, cv::Scalar(0,255,0), text_thickness, cv::LINE_AA);
            
            label = formatPose(tvecs[i], "tvec");
            int baseline=0;
            cv::Size text_size = cv::getTextSize(label, font, font_scale, text_thickness, &baseline);
            int x_right = bgr_mat.size().width - side_margin - text_size.width;
            
            cv::putText(bgr_mat, label, cv::Point(x_right, text_y), font, font_scale, cv::Scalar(0,255,0), text_thickness, cv::LINE_AA);
        }
        
        // before returning to Apple space, convert back to rgb
        cv::cvtColor(bgr_mat, output, cv::COLOR_BGR2RGB);
        
    }
    
    return output;
}

static cv::Mat detectArucoMarkers(const cv::Mat& mat, simd_float3x3 intrinsicMat)
{
    std::vector<int> markerIds;
    std::vector<std::vector<cv::Point2f>> markerCorners, rejectedCandidates;
    
    cv::aruco::DetectorParameters detectorParams = cv::aruco::DetectorParameters();
    cv::aruco::Dictionary dictionary = cv::aruco::getPredefinedDictionary(cv::aruco::DICT_ARUCO_ORIGINAL);
    cv::aruco::ArucoDetector detector(dictionary, detectorParams);

    
    cv::Mat output = mat.clone();
    
    if (output.channels() == 4)
    {
        cv::cvtColor(output, output, cv::COLOR_RGBA2RGB);
    }
    
    cv::Mat gray;
    cv::cvtColor(output, gray, cv::COLOR_RGB2GRAY);
    detector.detectMarkers(gray, markerCorners, markerIds, rejectedCandidates);
    
    float markerLength = 0.150; // m
        
    int font = cv::FONT_HERSHEY_SIMPLEX;
    double font_scale = 1.0;
    int text_thickness = 2;
    int side_margin = 10;
    int text_y = 50;
    
    cv::Mat objPoints(4, 1, CV_32FC3);
    objPoints.ptr<cv::Vec3f>(0)[0] = cv::Vec3f(-markerLength/2.f, markerLength/2.f, 0);
    objPoints.ptr<cv::Vec3f>(0)[1] = cv::Vec3f(markerLength/2.f, markerLength/2.f, 0);
    objPoints.ptr<cv::Vec3f>(0)[2] = cv::Vec3f(markerLength/2.f, -markerLength/2.f, 0);
    objPoints.ptr<cv::Vec3f>(0)[3] = cv::Vec3f(-markerLength/2.f, -markerLength/2.f, 0);
    
    size_t nMarkers = markerCorners.size();
    std::vector<cv::Vec3d> rvecs(nMarkers), tvecs(nMarkers);
    
    
    // Create OpenCV Mat for camera matrix (3x3 float type)
    cv::Mat camMatrix(3, 3, CV_32F);
    
    // Convert simd_float3x3 to cv::Mat using double for-loop
    for (int i = 0; i < 3; i++) {
        for (int j = 0; j < 3; j++) {
            // Note the transposition: simdMatrix is column-major, cv::Mat is row-major
            camMatrix.at<float>(i, j) = intrinsicMat.columns[i][j];
        }
    }
    
    //    std::cout << "Camera Matrix openCV:" << std::endl;
    //    std::cout << camMatrix << std::endl;
    //
    // Using NSLog
    //    NSLog(@"Apple Matrix:\n"
    //          "[%f, %f, %f\n"
    //          " %f, %f, %f\n"
    //          " %f, %f, %f]",
    //          intrinsicMat.columns[0][0], intrinsicMat.columns[1][0], intrinsicMat.columns[2][0],
    //          intrinsicMat.columns[0][1], intrinsicMat.columns[1][1], intrinsicMat.columns[2][1],
    //          intrinsicMat.columns[0][2], intrinsicMat.columns[1][2], intrinsicMat.columns[2][2]);
    //
    
    if(!markerIds.empty())
    {
        cv::Mat bgr_mat;
        cv::cvtColor(output, bgr_mat, cv::COLOR_RGBA2BGR);
        //saveCVMatToDocs(bgr_mat);
        
        // Calculate pose for each marker
        for (size_t i = 0; i < nMarkers; i++) {
            cv::solvePnP(objPoints, markerCorners.at(i), camMatrix, cv::Mat(), rvecs.at(i), tvecs.at(i));
        }
        
        cv::aruco::drawDetectedMarkers(output, markerCorners, markerIds);
        
        // before labelling, put it into bgr?
        cv::cvtColor(output, bgr_mat, cv::COLOR_RGBA2BGR);
        
        for(unsigned int i = 0; i < markerIds.size(); i++)
        {
            cv::drawFrameAxes(bgr_mat, camMatrix, cv::Mat(), rvecs[i], tvecs[i], markerLength * 1.5f, 2);
            
            std::string label = formatPose(rvecs[i], "rvec");
            cv::putText(bgr_mat, label, cv::Point(side_margin, text_y), font, font_scale, cv::Scalar(0,255,0), text_thickness, cv::LINE_AA);
            
            label = formatPose(tvecs[i], "tvec");
            int baseline=0;
            cv::Size text_size = cv::getTextSize(label, font, font_scale, text_thickness, &baseline);
            int x_right = bgr_mat.size().width - side_margin - text_size.width;
            
            cv::putText(bgr_mat, label, cv::Point(x_right, text_y), font, font_scale, cv::Scalar(0,255,0), text_thickness, cv::LINE_AA);
            
        
            //saveCVMatToDocs(bgr_mat, false);
        }
        
        // before returning to Apple space, convert back to rgb
        cv::cvtColor(bgr_mat, output, cv::COLOR_BGR2RGB);
        
    }
    
    return output;
}


// Static method
@interface UIImage (OpenCVWrapper)
- (void)convertToMat: (cv::Mat *)pMat: (bool)alphaExists;
@end

@implementation UIImage (OpenCVWrapper)

- (void)convertToMat: (cv::Mat *)pMat: (bool)alphaExists {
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



/*-----------------------------------------------------------------------*/

@implementation OpenCVWrapper

+ (NSString *)version {
//    cv::Mat rmat;
//    auto vec = cv::Vec3d(-1.78837, 2.38007, -0.668238);
//    rmat = GetRotMat(vec);

    
    
    return [NSString stringWithFormat:@"OpenCV Version: %s",  CV_VERSION];
}

+ (void) clearContainerData
{
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *documentsDirectory = [paths firstObject];
    NSError *error = nil;

    // Get the list of all files in the directory
    NSArray *files = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:documentsDirectory error:&error];

    if (error) {
        NSLog(@"Error reading directory: %@", error.localizedDescription);
    } else {
        for (NSString *file in files) {
            // Construct the full file path
            NSString *filePath = [documentsDirectory stringByAppendingPathComponent:file];
            NSError *deleteError = nil;
            
            // Delete the file
            if (![[NSFileManager defaultManager] removeItemAtPath:filePath error:&deleteError]) {
                NSLog(@"Could not delete file at path: %@, error: %@", filePath, deleteError.localizedDescription);
            } else {
                NSLog(@"Deleted file: %@", filePath);
            }
        }
    }
}

//+ (UIImage *)toGrayscale:(UIImage *)image {
//    cv::Mat mat;
//    [image convertToMat: &mat :false];
//    
//    cv::Mat gray;
//
//    if (mat.channels() > 1) {
//        cv::cvtColor(mat, gray, cv::COLOR_RGB2GRAY);
//    } else {
//        mat.copyTo(gray);
//    }
//
//    UIImage *grayImg = MatToUIImage(gray);
//    return grayImg;
//}
+ (UIImage *) toAruco : (UIImage *)image : (simd_float3x3) intrinsicMat : (simd_float4x4*) outMarkerPose : (bool*) detected
{
    cv::Mat mat;
    [image convertToMat: &mat :false];
    
//    NSLog(@"outMarkerPose in OBJC before aruco detection:");
//    for (int i = 0; i < 4; i++) { // Loop through rows
//        NSLog(@"[%f, %f, %f, %f]",
//              outMarkerPose->columns[0][i],
//              outMarkerPose->columns[1][i],
//              outMarkerPose->columns[2][i],
//              outMarkerPose->columns[3][i]); // Access elements
//    }
    
    cv::Mat displayImg = detectArucoMarkers(mat, intrinsicMat, outMarkerPose, detected);

    simd_float4x4 matrix = *outMarkerPose; // Dereference the pointer
     
//     NSLog(@"outMarkerPose in OBJC after aruco detection:");
//     for (int i = 0; i < 4; i++) { // Loop through rows
//         NSLog(@"[%f, %f, %f, %f]",
//               matrix.columns[0][i],
//               matrix.columns[1][i],
//               matrix.columns[2][i],
//               matrix.columns[3][i]); // Access elements
//     }
    
    
    UIImage *retImg = MatToUIImage(displayImg);

    return retImg;
}


+ (UIImage *) toGrayscale : (UIImage *)image : (simd_float3x3) intrinsicMat {
    cv::Mat mat;
    [image convertToMat: &mat :false];
        
//    cv::Mat gray;
//
//    if (mat.channels() > 1) {
//        cv::cvtColor(mat, gray, cv::COLOR_RGB2GRAY);
//    } else {
//        mat.copyTo(gray);
//    }
//
//    std::vector<int> markerIds;
//    std::vector<std::vector<cv::Point2f>> markerCorners, rejectedCandidates;
//    
//    cv::aruco::DetectorParameters detectorParams = cv::aruco::DetectorParameters();
//    cv::aruco::Dictionary dictionary = cv::aruco::getPredefinedDictionary(cv::aruco::DICT_6X6_250);
//    cv::aruco::ArucoDetector detector(dictionary, detectorParams);
//    detector.detectMarkers(gray, markerCorners, markerIds, rejectedCandidates);
//    
//    if (mat.channels() == 4)
//    {
//        cv::cvtColor(mat, mat, cv::COLOR_RGBA2RGB);
//    }
//    
//
//    
//    float markerLength = 150; // mm
//    
//    cv::Mat objPoints(4, 1, CV_32FC3);
//    objPoints.ptr<cv::Vec3f>(0)[0] = cv::Vec3f(-markerLength/2.f, markerLength/2.f, 0);
//    objPoints.ptr<cv::Vec3f>(0)[1] = cv::Vec3f(markerLength/2.f, markerLength/2.f, 0);
//    objPoints.ptr<cv::Vec3f>(0)[2] = cv::Vec3f(markerLength/2.f, -markerLength/2.f, 0);
//    objPoints.ptr<cv::Vec3f>(0)[3] = cv::Vec3f(-markerLength/2.f, -markerLength/2.f, 0);
//    
//    size_t nMarkers = markerCorners.size();
//    std::vector<cv::Vec3d> rvecs(nMarkers), tvecs(nMarkers);
//    
//
//    // Create OpenCV Mat for camera matrix (3x3 float type)
//    cv::Mat camMatrix(3, 3, CV_32F);
//    
//    // Convert simd_float3x3 to cv::Mat using double for-loop
//    for (int i = 0; i < 3; i++) {
//        for (int j = 0; j < 3; j++) {
//            // Note the transposition: simdMatrix is column-major, cv::Mat is row-major
//            camMatrix.at<float>(i, j) = intrinsicMat.columns[i][j];
//        }
//    }
//    
//    std::cout << "Camera Matrix openCV:" << std::endl;
//    std::cout << camMatrix << std::endl;
//    
//    // Using NSLog
//    NSLog(@"Apple Matrix:\n"
//          "[%f, %f, %f\n"
//          " %f, %f, %f\n"
//          " %f, %f, %f]",
//          intrinsicMat.columns[0][0], intrinsicMat.columns[1][0], intrinsicMat.columns[2][0],
//          intrinsicMat.columns[0][1], intrinsicMat.columns[1][1], intrinsicMat.columns[2][1],
//          intrinsicMat.columns[0][2], intrinsicMat.columns[1][2], intrinsicMat.columns[2][2]);
//    
//    if(!markerIds.empty())
//    {
//        cv::Mat bgr_mat;
//        cv::cvtColor(mat, bgr_mat, cv::COLOR_RGBA2BGR);
//        saveCVMatToDocs(bgr_mat);
//        
//        // Calculate pose for each marker
//        for (size_t i = 0; i < nMarkers; i++) {
//            cv::solvePnP(objPoints, markerCorners.at(i), camMatrix, cv::Mat(), rvecs.at(i), tvecs.at(i));
//        }
//            
//        cv::aruco::drawDetectedMarkers(mat, markerCorners, markerIds);
//
//        for(unsigned int i = 0; i < markerIds.size(); i++)
//            cv::drawFrameAxes(mat, camMatrix, cv::Mat(), rvecs[i], tvecs[i], markerLength * 1.5f, 2);
//    }
//    
//    

    cv::Mat displayImg = detectArucoMarkers(mat, intrinsicMat);
    UIImage *retImg = MatToUIImage(displayImg);

    return retImg;
}

+ (UIImage *)detectAruco:
       (UIImage *)image
       //positionArray:(float *)array
{
    cv::Mat mat;
    [image convertToMat: &mat :false];
    std::vector<int> markerIds;
    std::vector<std::vector<cv::Point2f>> markerCorners, rejectedCandidates;
    
    cv::aruco::DetectorParameters detectorParams = cv::aruco::DetectorParameters();
    cv::aruco::Dictionary dictionary = cv::aruco::getPredefinedDictionary(cv::aruco::DICT_6X6_250);
    cv::aruco::ArucoDetector detector(dictionary, detectorParams);
    
    cv::Mat grayMat;
    cv::cvtColor(mat, grayMat, cv::COLOR_RGB2GRAY);
    
    detector.detectMarkers(grayMat, markerCorners, markerIds, rejectedCandidates);
    
    cv::Mat outputImage = mat.clone();
    //cv::aruco::drawDetectedMarkers(outputImage, markerCorners, markerIds);
    
    UIImage *grayImg = MatToUIImage(outputImage);
    return grayImg;
}

@end
