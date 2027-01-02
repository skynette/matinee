#import "VLCEngineDrawable.h"
@import VLCKit;

@interface VideoDrawable () <VLCDrawable, VLCPictureInPictureDrawable, VLCPictureInPictureMediaControlling>
@property(nonatomic, weak) UIView *surface;
@property(atomic, weak) VLCMediaPlayer *player;
@property(nonatomic, weak) id<VLCPictureInPictureWindowControlling> controller;
@end

@implementation VideoDrawable

- (instancetype)initWithSurface:(UIView *)surface player:(VLCMediaPlayer *)player {
    self = [super init];
    if (self) {
        _surface = surface;
        _player = player;
    }
    return self;
}

- (void)addSubview:(UIView *)view {
    if (NSThread.isMainThread) [self.surface addSubview:view];
    else dispatch_async(dispatch_get_main_queue(), ^{ [self.surface addSubview:view]; });
}

- (CGRect)bounds {
    if (NSThread.isMainThread) return self.surface.bounds;
    __block CGRect bounds;
    dispatch_sync(dispatch_get_main_queue(), ^{ bounds = self.surface.bounds; });
    return bounds;
}

- (id<VLCPictureInPictureMediaControlling>)mediaController { return self; }

- (void (^)(id<VLCPictureInPictureWindowControlling>))pictureInPictureReady {
    __weak VideoDrawable *drawable = self;
    return ^(id<VLCPictureInPictureWindowControlling> controller) {
        dispatch_async(dispatch_get_main_queue(), ^{
            VideoDrawable *target = drawable;
            target.controller = controller;
            controller.stateChangeEventHandler = ^(BOOL active) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    VideoDrawable *current = drawable;
                    if (current.onState) current.onState(current.controller != nil, active);
                });
            };
            if (target.onState) target.onState(controller != nil, NO);
        });
    };
}

- (void)invalidatePlaybackState { [self.controller invalidatePlaybackState]; }
- (void)startPictureInPicture { [self.controller startPictureInPicture]; }
- (void)stopPictureInPicture {
    self.onState = nil;
    self.controller.stateChangeEventHandler = nil;
    [self.controller stopPictureInPicture];
    self.controller = nil;
}

- (int64_t)mediaTime { return self.player.time.value.longLongValue; }
- (int64_t)mediaLength { return self.player.media.length.value.longLongValue; }
- (BOOL)isMediaPlaying { return self.player.isPlaying; }
- (BOOL)isMediaSeekable { return self.player.isSeekable; }
- (void)play { [self.player play]; }
- (void)pause { [self.player pause]; }
- (void)seekBy:(int64_t)offset completion:(dispatch_block_t)completion {
    int delta = (int)MAX(INT_MIN, MIN(offset, INT_MAX));
    if (![self.player jumpWithOffset:delta completion:completion] && completion) completion();
}

@end
