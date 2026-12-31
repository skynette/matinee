#import <UIKit/UIKit.h>

@class VLCMediaPlayer;

NS_ASSUME_NONNULL_BEGIN
/// The Objective-C boundary for the optional VLCKit video output callbacks.
@interface VideoDrawable : NSObject
- (instancetype)initWithSurface:(UIView *)surface player:(VLCMediaPlayer *)player;
@property(nonatomic, copy, nullable) void (^onState)(BOOL available, BOOL active);
- (void)invalidatePlaybackState;
- (void)startPictureInPicture;
- (void)stopPictureInPicture;
@end
NS_ASSUME_NONNULL_END
