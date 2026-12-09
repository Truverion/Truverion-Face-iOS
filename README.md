<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/truverion-logo-dark.svg">
  <img src="assets/truverion-logo.svg" alt="Truverion" width="240">
</picture>

# Face Recognition and Liveness for iOS

Use Face Verify to register a face, match a live capture against an enrolled profile, and review the live liveness score and match details.

<p>
  <a href="https://drive.google.com/file/d/1vKnr5VEfY76yoHDrbSAmFUheKbCes3oF/view?usp=sharing"><img src="https://img.shields.io/static/v1?label=&amp;message=Download%20SDK&amp;color=22564B&amp;logo=apple&amp;style=for-the-badge&amp;logoColor=white&amp;labelColor=22564B" alt="Download the Truverion SDK"></a>
  &nbsp;&nbsp;
  <a href="https://docs.truverion.tech/face-biometrics/face-recognition-sdk/mobile/ios/sample-application"><img src="https://img.shields.io/static/v1?label=&amp;message=GitBook%20sample%20guide&amp;color=22564B&amp;logo=gitbook&amp;style=for-the-badge&amp;logoColor=white&amp;labelColor=22564B" alt="GitBook sample guide"></a>
</p>

[Features](#features) · [Requirements](#requirements) · [Setup](#setup) · [Sample application](#sample-application) · [Troubleshooting](#troubleshooting) · [Support](#contact--support)

## Features

- Register faces on the iPhone.
- Review live liveness scores and face matches.
- Manage registered profiles on the device.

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

For SDK access, licensing, or integration help, contact Truverion through any of these channels.

| Channel | Contact |
| --- | --- |
| <a href="mailto:contact@truverion.tech"><img src="https://img.shields.io/static/v1?label=&amp;message=Email&amp;color=22564B&amp;logo=maildotru&amp;style=flat&amp;logoColor=white&amp;labelColor=22564B" alt="Email"></a> | [contact@truverion.tech](mailto:contact@truverion.tech) |
| <a href="https://t.me/truverion"><img src="https://img.shields.io/static/v1?label=&amp;message=Telegram&amp;color=22564B&amp;logo=telegram&amp;style=flat&amp;logoColor=white&amp;labelColor=22564B" alt="Telegram"></a> | [@truverion](https://t.me/truverion) |
| <a href="https://wa.me/17062541372"><img src="https://img.shields.io/static/v1?label=&amp;message=WhatsApp&amp;color=22564B&amp;logo=whatsapp&amp;style=flat&amp;logoColor=white&amp;labelColor=22564B" alt="WhatsApp"></a> | [+1 (706) 254-1372](https://wa.me/17062541372) |

See the [GitBook support guide](https://docs.truverion.tech/resources-and-support/contact-and-support) for what to include when requesting a license or reporting an issue.

### Website and social channels

<p>
  <a href="https://truverion.tech"><img src="https://img.shields.io/static/v1?label=&amp;message=Website&amp;color=22564B&amp;logo=googlechrome&amp;style=flat&amp;logoColor=white&amp;labelColor=22564B" alt="Truverion website"></a>
  &nbsp;&nbsp;
  <a href="https://www.linkedin.com/company/truverion"><img src="https://img.shields.io/static/v1?label=&amp;message=LinkedIn&amp;color=22564B&amp;logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCI%2BPHBhdGggZmlsbD0id2hpdGUiIGQ9Ik00IDhoNHYxM0g0ek0xMCA4aDR2MmMxLTIgNy00IDcgNHY3aC00di03YzAtMy0zLTMtMyAwdjdoLTR6Ii8%2BPGNpcmNsZSBmaWxsPSJ3aGl0ZSIgY3g9IjYiIGN5PSI0IiByPSIyIi8%2BPC9zdmc%2B&amp;style=flat&amp;logoColor=white&amp;labelColor=22564B" alt="Truverion on LinkedIn"></a>
  &nbsp;&nbsp;
  <a href="https://www.facebook.com/share/1FbpXN8z6x/"><img src="https://img.shields.io/static/v1?label=&amp;message=Facebook&amp;color=22564B&amp;logo=facebook&amp;style=flat&amp;logoColor=white&amp;labelColor=22564B" alt="Truverion on Facebook"></a>
  &nbsp;&nbsp;
  <a href="https://x.com/Truverion"><img src="https://img.shields.io/static/v1?label=&amp;message=X&amp;color=22564B&amp;logo=x&amp;style=flat&amp;logoColor=white&amp;labelColor=22564B" alt="Truverion on X"></a>
</p>
