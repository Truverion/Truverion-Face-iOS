# Truverion Face for iOS

Face Verify registers faces from the camera or photo library, matches live captures against profiles stored on the iPhone, and shows liveness and match details.

[Download the Truverion Face iOS SDK](https://drive.google.com/file/d/1vKnr5VEfY76yoHDrbSAmFUheKbCes3oF/view?usp=sharing) · [Developer documentation](https://docs.truverion.tech) · [Contact & Support](#contact--support)

## Requirements

- A Mac with Xcode and an Apple development team for device signing.
- A physical iPhone with Developer Mode enabled. The app target is set to iOS 13.0 in Xcode.
- The matching SDK and a license for `tech.truverion.face.ios`.

## Run on an iPhone

1. Download the SDK. Place `facesdk.framework` beside `TruverionFace.xcodeproj`.
2. Create `license.txt` beside the Xcode project and add a license issued for `tech.truverion.face.ios`.
3. Open `TruverionFace.xcodeproj`. In the **FaceDemo** app target, choose your development team under **Signing & Capabilities** and enable automatic signing.
4. Select your connected iPhone, run with **⌘R**, and allow camera access when prompted.

## Try the demo

1. When the home screen shows **SDK ready**, tap **Open Camera** or **Choose a Photo** to register a face.
2. Open **Liveness + Recognition** and review the live liveness score.
3. Tap **Match details** to compare the live capture with the registered face. Open **Registered Faces** to manage local profiles.

## Sample application walkthrough

![Home, face registration, live matching, match results, a failed liveness check, and registered faces](docs/Truverion-Face-iOS-Branded-Walkthrough.webp)

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Xcode cannot find an SDK framework | Verify the framework names and location beside `TruverionFace.xcodeproj`. |
| Xcode cannot sign or install the app | Check the selected development team, device connection, and Developer Mode. |
| SDK activation fails | Check the license file location and confirm the license was issued for `tech.truverion.face.ios`. |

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
