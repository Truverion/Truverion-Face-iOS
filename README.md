# Truverion Face for iOS

Face registration from the camera or photo library, on-device face matching with live liveness scoring, and local management of registered profiles. The app bundle identifier is `tech.truverion.face.ios`.

[Download the Truverion Face iOS SDK](https://drive.google.com/file/d/1vKnr5VEfY76yoHDrbSAmFUheKbCes3oF/view?usp=sharing)

## Sample application walkthrough

![Six iPhone screens showing the home screen, face registration, live recognition, match results, a failed liveness check, and registered faces.](docs/Truverion-Face-iOS-Branded-Walkthrough.webp)

## Run on an iPhone

1. Put the iOS `facesdk.framework` beside `TruverionFace.xcodeproj`. The project already links and embeds it. The bridging header supports the common framework header names. If your SDK came with a different `FaceDemo-Bridging-Header.h`, copy the vendor header over the included file.
2. Add the SDK license for `tech.truverion.face.ios` to the empty `license.txt` beside the project. Replace the contents locally and keep your key private.
3. Open `TruverionFace.xcodeproj` in Xcode. Select the `FaceDemo` app target, enable automatic signing, and choose your Apple development team.
4. Connect and unlock your iPhone, enable Developer Mode, then select your iPhone by name in Xcode. Run the `FaceDemo` scheme with **⌘R** and allow camera access when prompted.

The home screen shows SDK activation status. Once it says **SDK ready**, tap **Open Camera** to take an enrollment photo or **Choose a photo** to use the photo library and tap **Liveness + recognition** to test a live match. The camera displays the SDK's current liveness score, and a successful match shows the registered and captured faces, similarity, and liveness.

[Truverion documentation](https://docs.truverion.tech)
