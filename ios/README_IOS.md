# DSM YouTube សម្រាប់ iPhone (iOS)

គម្រោងនេះជាកំណែ **Native iOS (Swift / SwiftUI + WKWebView)** នៃកម្មវិធី **DSM YouTube** ដែលមានមុខងារ៖
- **YouTube Ad-Free** (បិទពាណិជ្ជកម្មតាមរយៈ `WKContentRuleList` + JS/CSS Ad-Blocker + Instant Video Ad Skipper)
- **Background Play** (ចាក់សំឡេងបន្តទោះចាក់សោអេក្រង់ ឬប្តូរកម្មវិធី)
- **Picture-in-Picture (PiP)** (បើកអេក្រង់តូចអណ្តែតពេលមើលវីដេអូ)
- **Voice Search** (ស្វែងរកដោយសំឡេង ខ្មែរ / English តាមរយៈ `SFSpeechRecognizer`)
- **Bottom Navigation** (Home, Shorts, Subscriptions, You) + Dark Theme
- **App Update Checker** (ពិនិត្យកំណែ `.ipa` ថ្មីពី MediaFire ដោយស្វ័យប្រវត្តិ)

---

## ជំហានទី ១៖ Build ចេញជាហ្វាល់ `.ipa` ដោយឥតគិតថ្លៃតាម GitHub Actions (មិនបាច់មាន Mac)

1. បង្កើត Repository ថ្មីមួយនៅលើ [GitHub](https://github.com/new) (Public ឬ Private ក៏បាន)។
2. បើក PowerShell នៅក្នុង Folder គម្រោងនេះ រួចដំណើរការពាក្យបញ្ជា៖
   ```powershell
   git init
   git add .
   git commit -m "Add DSM YouTube iOS project and GitHub Actions IPA build"
   git branch -M main
   git remote add origin https://github.com/<USERNAME>/<REPO_NAME>.git
   git push -u origin main
   ```
   *(ឯកសារ `.gitignore` បានដកហ្វាល់ធំៗដូចជា `.rar` និង `.apk` ចេញរួចជាស្រេច ដើម្បីកុំឱ្យមានបញ្ហាពេល Push)*
3. ចូលទៅកាន់ GitHub Repository របស់លោកអ្នក → ចុច Tab **Actions** → ជ្រើសរើស **Build DSM YouTube iOS (.ipa)** (ឬចុច **Run workflow**)។
4. រង់ចាំប្រមាណ ២–៤ នាទី រួចចុចទាញយកហ្វាល់ **DSM-YouTube-iOS-IPA** នៅផ្នែក **Artifacts** ខាងក្រោម → ពន្លា `.zip` លោកអ្នកនឹងទទួលបានហ្វាល់ **`DSM-YouTube-V2026-12-06.ipa`**។

---

## ជំហានទី ២៖ តម្លើងហ្វាល់ `.ipa` លើ iPhone ពីកុំព្យូទ័រ Windows

លោកអ្នកអាចតម្លើងហ្វាល់ `.ipa` លើ iPhone ដោយប្រើកម្មវិធីណាមួយខាងក្រោម៖

### វិធីទី ១៖ ប្រើ Sideloadly (ងាយស្រួលបំផុតលើ Windows)
1. ទាញយក និងតម្លើង **Sideloadly** (https://sideloadly.io/) និង **iTunes** (ពីគេហទំព័រ Apple ផ្ទាល់ មិនមែន Microsoft Store)។
2. ដោតខ្សែ USB ភ្ជាប់ iPhone ជាមួយកុំព្យូទ័រ រួចចុច **Trust** លើ iPhone។
3. បើក Sideloadly → អូសហ្វាល់ `DSM-YouTube-V2026-12-06.ipa` ដាក់ចូល → វាយបញ្ចូល Apple ID → ចុច **Start**។
4. នៅលើ iPhone ចូលទៅ **Settings → General → VPN & Device Management** → ចុច **Trust** លើ Apple ID របស់លោកអ្នក រួចបើកកម្មវិធី **DSM YouTube** ប្រើប្រាស់បានភ្លាម!

### វិធីទី ២៖ ប្រើ AltStore / ESign / TrollStore
- អាចនាំចូលហ្វាល់ `DSM-YouTube-V2026-12-06.ipa` ដោយផ្ទាល់ក្នុង AltStore, ESign ឬ TrollStore ដើម្បីតម្លើងលើ iPhone។

### វិធីទី ៣៖ ប្រសិនបើមានម៉ាស៊ីន Mac + Xcode
```bash
cd ios
brew install xcodegen
xcodegen generate
open DSMYouTube.xcodeproj
```
រួចជ្រើសរើស iPhone របស់លោកអ្នក និងចុច **Run (⌘R)** ក្នុង Xcode។
