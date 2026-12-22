#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface OmniASRBridge : NSObject
+ (BOOL)prepareModelFolder:(NSURL *)folder error:(NSError **)error
    NS_SWIFT_NAME(prepare(folder:));
+ (void)unload;
+ (nullable NSArray<NSNumber *> *)transcribeSamples:(NSData *)samples
                                      modelFolder:(NSURL *)folder
                                    allowedTokens:(NSData *)allowed
                                      isCancelled:(BOOL (^)(void))isCancelled
                                             error:(NSError **)error
    NS_SWIFT_NAME(transcribe(samples:folder:allowed:isCancelled:));
@end

NS_ASSUME_NONNULL_END
