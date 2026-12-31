#import "GeneratedPluginRegistrant.h"

// O primeiro caminho é o do CocoaPods; no Swift Package Manager só o módulo existe.
#if __has_include(<firebase_messaging/FLTFirebaseMessagingPlugin.h>)
#import <firebase_messaging/FLTFirebaseMessagingPlugin.h>
#else
@import firebase_messaging;
#endif
