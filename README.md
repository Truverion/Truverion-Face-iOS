# Face Recognition and Liveness for iOS

Use Face Verify to register a face, match a live capture against an enrolled profile, and review the live liveness score and match details.

[Download the Truverion Face iOS SDK](https://drive.google.com/file/d/1vKnr5VEfY76yoHDrbSAmFUheKbCes3oF/view?usp=sharing) · [GitBook sample guide](https://docs.truverion.tech/face-biometrics/face-recognition-sdk/mobile/ios/sample-application)

[Requirements](#requirements) · [Setup](#setup) · [Sample application](#sample-application) · [Troubleshooting](#troubleshooting) · [Contact & Support](#contact--support)

## Requirements

| Item | Required for this sample |
| --- | --- |
| Build tools | Xcode and an Apple development team for device signing |
| Test device | Physical iPhone with Developer Mode enabled. The Xcode app target is set to iOS 13.0. |
| Bundle ID | `tech.truverion.face.ios` |
| SDK and license | Use the SDK package for this sample and a license issued for the ID above. |

## Setup

### Get the source

```bash
git clone https://github.com/Truverion/Truverion-Face-iOS.git
cd Truverion-Face-iOS
```

### Install the SDK and run in Xcode

1. Download the SDK. Place `facesdk.framework` beside `TruverionFace.xcodeproj`.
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

## Contact & Support

Contact Truverion for SDK integration, demo access, licensing, or technical support. See the [GitBook support guide](https://docs.truverion.tech/resources-and-support/contact-and-support) for what to include in your request.

| Channel | Contact |
| --- | --- |
| ✉️ Email | [contact@truverion.tech](mailto:contact@truverion.tech) |
| ✈️ Telegram | [@truverion](https://t.me/truverion) |
| 💬 WhatsApp | [+1 (706) 254-1372](https://wa.me/17062541372) |

### Website & social links

| Channel | Link |
| --- | --- |
| 🌐 Website | [truverion.tech](https://truverion.tech) |
| 💼 LinkedIn | [Truverion](https://www.linkedin.com/company/truverion) |
| ⓕ Facebook | [Truverion](https://www.facebook.com/share/1FbpXN8z6x/) |
| 𝕏 X | [@Truverion](https://x.com/Truverion) |
