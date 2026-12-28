# Show Just This

Hand over your phone to show one photo, and that photo is all Telegram shows. One tap to lock, Face ID to get back.

[![A swipe too far shows the ring, the lock leaves one photo, the same swipe now finds nothing, the lock opens and ⋯ comes out of it](media/preview.jpg)](media/demo.mp4)

▶︎ **Demo video:** [`media/demo.mp4`](media/demo.mp4) (1920×1920, 60 fps, 19 s, loops)

A working iPhone prototype of a feature for Telegram's photo viewer. UIKit, iOS 26, no dependencies. An unofficial
concept, not a client.

## Why

You show a friend a photo from a chat. They take the phone and swipe, out of habit. Three swipes later they are looking
at something you did not mean to show.

Today you hold the phone yourself, forward the photo somewhere safe, or set up Guided Access in advance. Guided Access
stops the swiping only by turning touch off, so nobody can zoom in either.

## What it does

1. **Tap the lock** next to ⋯ in the photo viewer. The name, the caption and the buttons leave. The lock closes, says
   *Only this photo is visible* in the middle of the bar, and leaves too.
2. **Hand over the phone.** Swiping sideways or pulling down moves the photo a little and it comes back, like the last
   photo in any gallery. Zooming works. Nothing says "locked", so nobody feels accused.
3. **Tap the photo** and the lock appears in the corner, alone. Tap again and it hides. It is the rule the viewer
   already has for its buttons.
4. **Tap the lock**, look at the phone, and everything is back on the same photo. The lock opens and slides aside, and
   ⋯ comes out of its glass like a drop, the way iOS menus grow out of their buttons.

A photo from an album asks first: *Just This Photo* or *Whole Album*. Under the lock it is too late to add more.

![The viewer, the number while paging, the menu, the first-time note, the message, the locked photo, the lock after a tap, Face ID](media/states.jpg)

## Details

- **The other photos are not covered, they are not there.** Under the lock they leave the scroll view, so nothing shows
  at the edge while the photo bounces.
- **No number.** *2 of 4* does not show under the lock: it would tell the guest that there is more.
- **The lock is saved.** Quit the app, open it again, and it opens to the same photo, never to the chat.
- **The owner opens it.** Face ID and Touch ID fall back to the iPhone passcode, with the system's own prompts. Without
  a passcode the lock does not turn on, because anyone could open it.
- **Leaving takes a second swipe** while the lock is on (`preferredScreenEdgesDeferringSystemGestures`).
- **Accessibility.** With VoiceOver on, the lock stays available: a hidden one could not be found by ear. With Reduce
  Motion the photo does not follow a pull down and the buttons do not slide.
- **It covers Telegram, not the iPhone.** Other apps and their notifications stay reachable. The first-time note says so.

## How it works

| File | What |
|---|---|
| `ShowJustThis/Feature/ViewerLock.swift` | What is locked, where it is saved, the owner check |
| `ShowJustThis/Feature/LockButton.swift` | The button: open, closed, and the short message |
| `ShowJustThis/Feature/LockIntroController.swift` | The note before the first lock |
| `ShowJustThis/Demo/PhotoViewerController.swift` | The viewer. What the lock changes is under `MARK: What the lock changes` |
| `ShowJustThis/Demo/ChatViewController.swift`, `PhotoPageView.swift` | A stand-in for Telegram's chat and photo |
| `ShowJustThis/Demo/SimulatedFaceID.swift` | The look of Face ID for the simulator, which has no camera |
| `ShowJustThisUITests/LockTests.swift` | Tries to get out from under the lock |

**Where it goes in Telegram-iOS.** Read from the source of 13.5 (`4334a02`), not built into Telegram. Paths are inside `submodules/`.

| Change | File |
|---|---|
| The button next to ⋯ | `GalleryUI/Sources/Items/ChatImageGalleryItem.swift`, `_rightBarButtonItems` |
| No paging | `GalleryUI/Sources/GalleryPagerNode.swift`, `pagingEnabledPromise` |
| Buttons and closing | `GalleryUI/Sources/GalleryControllerNode.swift`, `setControlsHidden`, `dismiss` |
| ⋯ coming out of the lock | `TelegramUI/Components/NavigationBarComponent/Sources/NavigationBarGlassAnimation.swift`, which has the springs of iOS toolbars |
| Passcode fallback | `LocalAuth/Sources/LocalAuth.swift`, which accepts biometrics only today |
| Second swipe to leave | `Display/Source/NativeWindowHostView.swift` |

No server changes: the lock lives on the device.

## Run

Open `ShowJustThis.xcodeproj` in Xcode, pick an iPhone simulator and Run.

The simulator shows Face ID as a blank card, so there the demo plays its look and always agrees. An iPhone uses the real
one. Launch arguments:

- `-reset` shows the first-time note again;
- `-systemFaceID` brings the system's own prompt to the simulator. Enroll Face ID, then send a matching or a
  non-matching face.

The tests do exactly that:

```sh
xcodebuild test -project ShowJustThis.xcodeproj -scheme ShowJustThis \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
```

## Notes and limits

- **Checked** in the iPhone 18 Pro simulator, iOS 27.3, with eight UI tests: swipes in four directions, zoom, tap to show
  and hide the lock, the ⋯ menu, leaving and relaunching, a wrong face twice, cancelling, the right face, an album.
- **Tried by hand** on an iPhone 14 Pro Max, iOS 27.2.1: the main flow, from the lock to the real Face ID and back.
- **Not checked:** on a real iPhone, a wrong face and relaunching; anywhere, the passcode fallback, Touch ID, an iPhone
  without a passcode, VoiceOver, Reduce Motion.
- **Not in the prototype:** hiding Telegram's own message banners, calls, videos, landscape and iPad.
- The chat is local. Nothing is sent anywhere.
- The viewer around the lock follows Telegram 13.5. *View in Chat* and *Reply* go back to the chat, the other items only
  say that they are not part of the demo.
- With one more button on the right, the owner's title has 162 pt instead of Telegram's 178, so that it stays in the
  middle. Long names are cut a little earlier.
- **In the video,** everything on the screen is recorded from this prototype, slowed down for the recording and played
  back at its usual speed. Added in editing: the phone frame, the backgrounds, the touch rings, the photos beside the
  phone, the parts that lift off the screen, the camera, the freeze and the rewind. The drop plays one and a half times
  slower than in the app, and Face ID, shortened a little, is the stand-in from the simulator.

## License and credits

Code: [GPL-2.0](LICENSE), the license of [Telegram-iOS](https://github.com/TelegramMessenger/Telegram-iOS). Sizes, fonts
and the menu of the viewer follow its source.

Photos are from Unsplash, under the [Unsplash License](https://unsplash.com/license), and are not part of the code license:
[puppy](https://images.unsplash.com/photo-1552053831-71594a27632d), [dog in the sea](https://images.unsplash.com/photo-1530281700549-e82e7bf110d6),
[dog on the beach](https://images.unsplash.com/photo-1587300003388-59208cc962cb), [ring](https://images.unsplash.com/photo-1605100804763-247f67b3557e).
