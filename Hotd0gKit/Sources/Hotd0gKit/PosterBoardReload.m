//
//  PosterBoardReload.m
//  Hotd0gKit
//

#import "PosterBoardReload.h"
#import <objc/message.h>
#import <dlfcn.h>

int hd_terminate_posterboard(void) {
    @try {
        Class serviceClass = NSClassFromString(@"FBSSystemService");
        if (!serviceClass) {
            dlopen("/System/Library/PrivateFrameworks/FrontBoardServices.framework/FrontBoardServices", RTLD_NOW);
            serviceClass = NSClassFromString(@"FBSSystemService");
        }
        if (!serviceClass) return 0;

        SEL sharedSel = sel_registerName("sharedService");
        id (*sharedService)(id, SEL) = (id (*)(id, SEL))objc_msgSend;
        id service = sharedService((id)serviceClass, sharedSel);
        if (!service) return 0;

        SEL terminateSel = sel_registerName("terminateApplication:forReason:andReport:withDescription:");
        if (![service respondsToSelector:terminateSel]) return 0;

        void (*terminate)(id, SEL, id, long long, BOOL, id) =
            (void (*)(id, SEL, id, long long, BOOL, id))objc_msgSend;
        terminate(service, terminateSel, @"com.apple.PosterBoard", 2, NO, @"Jelly refresh");
        return 1;
    } @catch (__unused NSException *exception) {
        return -1;
    }
}
