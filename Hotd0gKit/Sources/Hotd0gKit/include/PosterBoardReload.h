//
//  PosterBoardReload.h
//  Hotd0gKit
//
//  Ends the hidden PosterBoard app through FrontBoard's FBSSystemService so the
//  next wallpaper-gallery open launches it fresh and re-reads its descriptor
//  store — new wallpapers then show up without a respring.
//

#ifndef PosterBoardReload_h
#define PosterBoardReload_h

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Terminates com.apple.PosterBoard in the background.
/// Returns 1 when the request was sent, 0 when the private service is
/// unavailable, and a negative value when the call threw.
int hd_terminate_posterboard(void);

NS_ASSUME_NONNULL_END

#endif /* PosterBoardReload_h */
