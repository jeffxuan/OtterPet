import Darwin
import Foundation

let path = "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote"
guard let handle = dlopen(path, RTLD_LAZY) else {
    fatalError("MediaRemote unavailable")
}
defer { dlclose(handle) }

guard dlsym(handle, "MRMediaRemoteSendCommand") != nil else {
    fatalError("MRMediaRemoteSendCommand unavailable")
}

print("ok MediaRemote MRMediaRemoteSendCommand")
