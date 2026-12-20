// PHOTO (disabled, 20 Dec 2026): member and gym photos are switched off to keep
// server and storage costs low. While this is false every screen shows the
// initials avatar ("PS", "IF"), even for old records that still have a link.
//
// To bring photos back, follow PHOTOS.md: set this to true, un-comment the
// blocks marked "PHOTO (disabled, see PHOTOS.md)", and put the files in cloud
// storage (never on the Render server disk, it is wiped on every deploy).
const bool kPhotosEnabled = false;

/// A photo link the app should show (only when photos are on).
bool showPhoto(String? url) =>
    kPhotosEnabled && url != null && url.trim().startsWith('http');
