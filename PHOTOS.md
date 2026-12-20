# Member and gym photos: switched off

**Status:** off since 20 Dec 2026, to keep server and storage costs low before launch.
Everyone (members and gyms) shows an initials avatar, such as "PS" or "IF".

Search both repos for `PHOTO (disabled` to find every place that was switched off.

## Why it was switched off

- Photos were saved on the Render server's own disk (`uploads/`). That disk is wiped on
  every deploy and restart, so uploaded photos disappeared (a gym photo uploaded on
  19 Dec 2026 returned 404 the next day).
- Photo links were saved as `http://…`, because the server has no `trust proxy`.
  Android release builds block plain `http`.
- Cost: storing every member's photo for many gyms needs real storage and bandwidth.

## How to bring photos back

Do not go back to the server disk. Use cloud object storage:

| Storage | Notes |
|---|---|
| Cloudflare R2 | Cheapest for images; free tier; no download (egress) charge. |
| Firebase Storage | Already have a Firebase project; needs the Blaze plan. |
| Cloudinary | Free plan without a card; can resize. |

Keep photos small: about **256×256 px, ~20 KB** for members and ~100 KB for a gym.
The members list only shows a 44 px circle.

### App (`zym_app`)

1. `lib/utils/photo_config.dart`: set `kPhotosEnabled = true`.
2. `pubspec.yaml`: un-comment `image_picker`, `image_cropper`, `image`, then run `flutter pub get`.
3. `lib/utils/image_helper.dart`: remove the `/*` and `*/` around the file.
   Lower `maxSizeInKb` and the size to about 256 px / 20 KB.
4. `android/app/src/main/AndroidManifest.xml`: un-comment the `UCropActivity` entry.
5. Un-comment the blocks marked `PHOTO (disabled, see PHOTOS.md)` in:
   - `owner/features/member/presentation/pages/add_member_page.dart`
     (the picker, `pickImage`, the existing-photo variables, the imports);
   - `owner/features/member/presentation/cubit/member_cubit.dart` (sending the file);
   - `owner/features/profile/presentation/pages/create_gym_profile_page.dart` (the upload circle,
     `pickImage`, the imports). Remove the plain `CircleAvatar` put in place of the upload circle.
   - `update_gym_profile_page.dart` (Edit gym) was rebuilt: only `pickImage` and the import are kept
     (commented). Add a photo control at the top of the form and pass `selectedImage` (it already is).
   - `owner/features/profile/presentation/cubit/gym_profile_cubit.dart` (sending the file).
6. `owner/features/profile/presentation/pages/gym_details_page.dart` was rebuilt without photos
   (it shows the gym initials). Add the gym photo to its top card if you want it there.
7. Run `flutter analyze`, then the tests. Update `test/photos_off_test.dart`, which
   checks that photos stay off.

### Backend (`zym_backend`)

1. Add an upload step that sends the file to the cloud storage and returns its
   `https://` link. Replace the old disk `middleware/uploadMiddleware.js` (do not
   re-enable disk storage).
2. `routes/memberRoutes.js` and `routes/gymProfileRoutes.js`: swap `formFields` back to
   the upload middleware, and un-comment the `PHOTO (disabled)` blocks. Build the link
   from the cloud storage, not from `req.protocol` / `req.get("host")`.
3. Stop clearing the old links on edit (the `profilePhoto = ""` / `profile.gymImage = ""`
   lines marked "Old links point at files the server disk has lost").
4. `app.js`: the `/uploads` static route is not needed with cloud storage.
5. Update the "photos are switched off" tests in `tests/ownerPanel.test.js`.
