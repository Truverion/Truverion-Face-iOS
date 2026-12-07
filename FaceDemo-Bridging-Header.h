#if __has_include(<facesdk/facesdk.h>)
#import <facesdk/facesdk.h>
#elif __has_include(<facesdk/FaceSDK.h>)
#import <facesdk/FaceSDK.h>
#else
#error "Install the iOS facesdk.framework beside the Xcode project."
#endif
