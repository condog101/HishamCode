//
//  OpenCVWrapper.h
//  EnterpriseSDKTester
//
//  Created by Hisham Iqbal on 08/03/2025.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <simd/simd.h>

NS_ASSUME_NONNULL_BEGIN

@interface OpenCVWrapper : NSObject
+ (NSString *)version;
+ (void) clearContainerData;
+ (UIImage *)toGrayscale:(UIImage *)image:
                         (simd_float3x3) intrinsicMat;
+ (UIImage *)detectAruco:(UIImage *)image;
           //positionArray:(float *)array;

+ (UIImage *)toAruco: (UIImage *)image:
                      (simd_float3x3) intrinsicMat :
                      (simd_float4x4 *) outMarkerPose :
                      (bool *) detected  ;

@end

NS_ASSUME_NONNULL_END
