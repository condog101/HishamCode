//
//  SpineRegModule.m
//  EnterpriseSDKTester
//
//  Created by Hisham Iqbal on 24/06/2025.
//

#import "SpineRegModule.h"
#include <vector>
#import <simd/simd.h>
#import <map>
#include <mutex>

@implementation SpineRegModule

@end

struct SpineRegisterTool
{
    SpineRegisterTool(simd_float4x4 toolTransform)
    {
        mTip2ToolTform = toolTransform;
    }
    
    simd_float3 GetProbePointInTargetCoords(simd_float4x4 toolPose,
                                            simd_float4x4 targetPose)
    {
        simd_float4x4 result = simd_mul(simd_inverse(targetPose), simd_mul(toolPose, mTip2ToolTform));
        
        simd_float3 tip_position = simd_make_float3(result.columns[3].x, result.columns[3].y, result.columns[3].z);
        
        return tip_position;
    }
    
    bool AddPoint(simd_float4x4 toolPose,
                  simd_float4x4 targetPose)
    {
        simd_float3 point = GetProbePointInTargetCoords(toolPose, targetPose);
        std::lock_guard<std::mutex> lock(mBufferMutex);

        if (mCollectedPoints.empty() || simd_length(point - mCollectedPoints.back()) > 0.001f)
        {
            mCollectedPoints.emplace_back(point);
            return true;
        }

        return false;
    }
    
    bool ResetFreePointCollection()
    {
        {
            std::lock_guard<std::mutex> lock(mBufferMutex);
            this->mCollectedPoints.clear();
        }
        
        return true;
    }
    
    bool SetTip2ToolTform(simd_float4x4 toolTform)
    {
        mTip2ToolTform = toolTform;
        return true;
    }
    
    std::vector<simd_float3> RetrieveInternalCollectedPoints()
    {
        std::vector<simd_float3> points;
        {
            std::lock_guard<std::mutex> lock(mBufferMutex);
            points = std::vector<simd_float3>(this->mCollectedPoints);
        }
        
        return points;
    }
    
    std::string StringifyCollectedBuffer()
    {
        std::string result;
        if (mCollectedPoints.empty())
        {
            return result;
        }
        
        for (size_t i = 0; i < mCollectedPoints.size(); ++i)
        {
            const auto& entry = mCollectedPoints[i];
            result += std::to_string(entry.x) + "," +
                      std::to_string(entry.y) + "," +
                      std::to_string(entry.z);
            
            if (i != mCollectedPoints.size() - 1)
            {
                result += ";";
            }
        }

        return result;
    }
    
private:
    std::mutex mBufferMutex;
    std::vector<simd_float3> mCollectedPoints;
    simd_float4x4 mTip2ToolTform = matrix_identity_float4x4;
    
    
};
