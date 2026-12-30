<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/truverion-logo-dark.svg">
  <img src="assets/truverion-logo.svg" alt="Truverion" width="240">
</picture>

# Face Recognition and Liveness Detection SDK for iOS

Build an offline face matching flow in Swift with Truverion’s iOS SDKs. Register a face from the iPhone camera or photo library and compare a live capture with saved profiles on the device.

Open **Match details** to review a result. Use **Liveness + Recognition** to evaluate passive face anti-spoofing during a match.

[Face Recognition SDK](https://truverion.tech/face-recognition-sdk/) · [Face Liveness Detection SDK](https://truverion.tech/face-liveness-detection-sdk/) · [Face Verification Lab](https://truverion.tech/face-verification-lab/) · [iOS Face Recognition API](https://docs.truverion.tech/face-biometrics/face-recognition-sdk/mobile/ios/api-reference) · [iOS Liveness API](https://docs.truverion.tech/face-biometrics/face-liveness-detection-sdk/mobile/ios/api-reference)

## Download the demo

Demo downloads are available by request.

1. **[Request access](mailto:contact@truverion.tech?subject=Demo%20access%20request%20%E2%80%94%20Truverion-Face-iOS.zip).** Include the email address associated with the Google account you’ll use to download the demo.
2. **[Download Truverion-Face-iOS.zip](https://drive.google.com/file/d/1HOPbmWouaMYUXlz8l_hrYO0oIVhLnQJC/view?usp=sharing).** Once access is granted, sign in with that account, extract the ZIP, and follow the [setup instructions](#setup).

[Platform guide](https://docs.truverion.tech/face-biometrics/face-recognition-sdk/mobile/ios/sample-application) · [Requirements](#requirements) · [Setup](#setup) · [Walkthrough](#walkthrough) · [Support](#contact--support)

## Features

- On-device face recognition for iOS
- Face registration using camera or photo library
- Real-time facial matching
- Passive face liveness detection
- Face anti-spoofing
- Facial similarity and liveness scoring
- Configurable matching and liveness thresholds
- Registered face profile management
- Offline biometric processing
- Swift and Xcode integration
- Bundle ID-based license activation

## Requirements

| Item | Required for this sample |
| --- | --- |
| Build tools | Xcode and an Apple development team for device signing |
| Test device | Physical iPhone with Developer Mode enabled. The Xcode app target is set to iOS 13.0. |
| Bundle ID | `tech.truverion.face.ios` |
| SDK and license | Use the SDK package for this sample and a license issued for the ID above. |

## Setup

### Open the project

Use the extracted demo folder for the setup steps below.

### Install the SDK and run in Xcode

1. Place `facesdk.framework` beside `TruverionFace.xcodeproj`.
2. Create `license.txt` beside the Xcode project and add a license issued for `tech.truverion.face.ios`.
3. Open `TruverionFace.xcodeproj`. In the **FaceDemo** app target, choose your development team under **Signing & Capabilities** and enable automatic signing.
4. Select your connected iPhone, run with **⌘R**, and allow camera access when prompted.

## Sample application

Launch the app and wait for **SDK ready** before starting the workflow.

| Workflow | Start here | What to look for |
| --- | --- | --- |
| Register a face | **Open Camera** or **Choose a Photo** | Save a reference face on the iPhone. |
| Check liveness and match | **Liveness + Recognition** | Review the live liveness score while the app checks for a match. |
| Review a match | **Match details** | Compare the live capture with the registered face. |
| Manage profiles | **Registered Faces** | Review or manage the faces stored on the device. |

### Walkthrough

![Home, face registration, live matching, match results, a failed liveness check, and registered faces](docs/Truverion-Face-iOS-Branded-Walkthrough.webp)

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Xcode cannot find an SDK framework | Verify the framework names and location beside `TruverionFace.xcodeproj`. |
| Xcode cannot sign or install the app | Check the selected development team, device connection, and Developer Mode. |
| SDK activation fails | Check the license file location and confirm the license was issued for `tech.truverion.face.ios`. |

## Next steps

- [Read the GitBook sample guide](https://docs.truverion.tech/face-biometrics/face-recognition-sdk/mobile/ios/sample-application) for the platform walkthrough.
- [Check platform compatibility](https://docs.truverion.tech/get-started/platform-compatibility) before integrating the SDK.
- Explore the companion demo in [Face for Android](https://github.com/Truverion/Truverion-Face-Android-Demo).
- Explore [face comparison](https://github.com/Truverion/Truverion-Face-Recognition-Demo) and [face liveness detection](https://github.com/Truverion/Truverion-Face-Liveness-Detection-Demo) on Linux.

## Licensing and Evaluation

The Truverion Face Recognition and Face Liveness Detection SDKs for iOS are available for evaluation and commercial deployment.

- Perpetual commercial licensing
- One-time payment
- Unlimited verification within licensed deployments
- No per-verification fees
- Bundle ID-based licensing

[View Pricing and Licensing](https://truverion.tech/pricing/) · [Request SDK Access](https://truverion.tech/contact-us/)

## Contact & Support

Contact us for SDK access, licensing, or help integrating this demo.

<p>
  <img src="https://api.iconify.design/material-symbols/mail-rounded.svg?color=%23526473" width="16" height="16" alt="Email"> : <a href="mailto:contact@truverion.tech">contact@truverion.tech</a><br>
  <img src="https://api.iconify.design/logos/whatsapp-icon.svg" width="16" height="16" alt="WhatsApp"> : <a href="https://wa.me/17062541372">+1 (706) 254-1372</a><br>
  <img src="https://api.iconify.design/logos/telegram.svg" width="16" height="16" alt="Telegram"> : <a href="https://t.me/truverion">@truverion</a>
</p>

[Demo documentation](https://docs.truverion.tech/face-biometrics/face-recognition-sdk/mobile/ios/sample-application) · [Support request guide](https://docs.truverion.tech/resources-and-support/contact-and-support)

<p>
  <a href="https://truverion.tech"><img src="https://raw.githubusercontent.com/Truverion/.github/75998e612f209fe737915818ab7ba93ee8af9c24/profile/assets/contact/truverion-mark.svg" width="24" height="24" alt="Truverion website"></a>
  &emsp;
  <a href="https://www.linkedin.com/company/truverion"><img src="https://api.iconify.design/devicon/linkedin.svg" width="24" height="24" alt="Truverion on LinkedIn"></a>
  &emsp;
  <a href="https://www.facebook.com/truverion"><img src="https://api.iconify.design/logos/facebook.svg" width="24" height="24" alt="Truverion on Facebook"></a>
  &emsp;
  <a href="https://x.com/Truverion"><img src="https://api.iconify.design/fa6-brands/square-x-twitter.svg" width="24" height="24" alt="Truverion on X"></a>
</p>
