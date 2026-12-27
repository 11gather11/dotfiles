#include <CoreAudio/CoreAudio.h>
#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include <dispatch/dispatch.h>
#include <stdbool.h>
#include <stdio.h>

static const AudioObjectPropertyAddress default_output = {
    kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal,
    kAudioObjectPropertyElementMain};
static const AudioObjectPropertyAddress output_mute = {
    kAudioDevicePropertyMute, kAudioObjectPropertyScopeOutput,
    kAudioObjectPropertyElementMain};
static const AudioObjectPropertyAddress device_uid = {
    kAudioDevicePropertyDeviceUID, kAudioObjectPropertyScopeGlobal,
    kAudioObjectPropertyElementMain};
static const AudioObjectPropertyAddress device_for_uid = {
    kAudioHardwarePropertyTranslateUIDToDevice, kAudioObjectPropertyScopeGlobal,
    kAudioObjectPropertyElementMain};

static bool locked;
// UIDs of the devices this process muted, so that one the user had muted
// stays muted. A device ID would not survive a reconnect.
static CFMutableArrayRef muted_uids;

static bool set_mute(AudioDeviceID device, UInt32 mute) {
  OSStatus status = AudioObjectSetPropertyData(device, &output_mute, 0, NULL,
                                               sizeof mute, &mute);
  if (status != noErr)
    fprintf(stderr, "cannot set mute=%u on device %u: %d\n", mute, device,
            status);
  return status == noErr;
}

static void mute_default_output(void) {
  AudioDeviceID device = kAudioObjectUnknown;
  UInt32 size = sizeof device;
  if (AudioObjectGetPropertyData(kAudioObjectSystemObject, &default_output, 0,
                                 NULL, &size, &device) != noErr ||
      device == kAudioObjectUnknown)
    return;

  UInt32 muted = 0;
  size = sizeof muted;
  if (AudioObjectGetPropertyData(device, &output_mute, 0, NULL, &size,
                                 &muted) != noErr) {
    fprintf(stderr, "output device %u has no mute control\n", device);
    return;
  }
  if (muted)
    return;

  CFStringRef uid = NULL;
  size = sizeof uid;
  if (AudioObjectGetPropertyData(device, &device_uid, 0, NULL, &size, &uid) !=
          noErr ||
      uid == NULL)
    return;
  if (set_mute(device, 1))
    CFArrayAppendValue(muted_uids, uid);
  CFRelease(uid);
}

static void restore_outputs(void) {
  for (CFIndex i = CFArrayGetCount(muted_uids) - 1; i >= 0; i--) {
    CFStringRef uid = CFArrayGetValueAtIndex(muted_uids, i);
    AudioDeviceID device = kAudioObjectUnknown;
    UInt32 size = sizeof device;
    // A disconnected device stays listed until it is the output again.
    if (AudioObjectGetPropertyData(kAudioObjectSystemObject, &device_for_uid,
                                   sizeof uid, &uid, &size, &device) == noErr &&
        device != kAudioObjectUnknown && set_mute(device, 0))
      CFArrayRemoveValueAtIndex(muted_uids, i);
  }
}

static void apply(void) {
  if (locked)
    mute_default_output();
  else
    restore_outputs();
}

static void on_lock_change(CFNotificationCenterRef center __unused,
                           void *observer __unused, CFNotificationName name,
                           const void *object __unused,
                           CFDictionaryRef info __unused) {
  locked = CFEqual(name, CFSTR("com.apple.screenIsLocked"));
  apply();
}

static bool screen_is_locked(void) {
  CFDictionaryRef session = CGSessionCopyCurrentDictionary();
  if (session == NULL)
    return false;
  bool result = CFDictionaryGetValue(
                    session, CFSTR("CGSSessionScreenIsLocked")) == kCFBooleanTrue;
  CFRelease(session);
  return result;
}

int main(void) {
  muted_uids = CFArrayCreateMutable(NULL, 0, &kCFTypeArrayCallBacks);

  CFNotificationCenterRef center = CFNotificationCenterGetDistributedCenter();
  CFNotificationCenterAddObserver(
      center, NULL, on_lock_change, CFSTR("com.apple.screenIsLocked"), NULL,
      CFNotificationSuspensionBehaviorDeliverImmediately);
  CFNotificationCenterAddObserver(
      center, NULL, on_lock_change, CFSTR("com.apple.screenIsUnlocked"), NULL,
      CFNotificationSuspensionBehaviorDeliverImmediately);

  OSStatus status = AudioObjectAddPropertyListenerBlock(
      kAudioObjectSystemObject, &default_output, dispatch_get_main_queue(),
      ^(UInt32 count __unused,
        const AudioObjectPropertyAddress *addresses __unused) {
        apply();
      });
  if (status != noErr) {
    fprintf(stderr, "cannot watch the default output device: %d\n", status);
    return 1;
  }

  locked = screen_is_locked();
  apply();
  CFRunLoopRun();
  return 0;
}
