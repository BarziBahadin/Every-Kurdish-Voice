#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface OmniASRBridge : NSObject
+ (BOOL)prepareModelFolder:(NSURL *)folder error:(NSError **)error
    NS_SWIFT_NAME(prepare(folder:));
+ (nullable NSArray<NSNumber *> *)transcribeSamples:(NSData *)samples
                                      modelFolder:(NSURL *)folder
                                      isCancelled:(BOOL (^)(void))isCancelled
                                             error:(NSError **)error
    NS_SWIFT_NAME(transcribe(samples:folder:isCancelled:));
@end

NS_ASSUME_NONNULL_END
