//
//  BoardTracker.h
//  EnterpriseSDKTester
//
//  Created by Hisham Iqbal on 28/05/2025.
//

#import <Foundation/Foundation.h>
#import <simd/simd.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

struct TrackerImpl;

@interface BoardTracker : NSObject

@property struct TrackerImpl *trackerImpl;

- (id) init
    :(simd_float3x3)    intrinsicMat;

- (UIImage *) processLatestFrame:
                      (UIImage *) image;

- (void) RequestPose:
                      (NSString *) key :
                      (simd_float4x4 *) outMarkerPose :
                      (bool *) detected  ;


@end

NS_ASSUME_NONNULL_END
