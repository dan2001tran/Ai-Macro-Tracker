# Running the app on your iPhone with TestFlight

Every push to `main` that touches `ios/` archives the app on Dan's MacBook
(the self-hosted runner `dans-macbook-pro`), signs it with Apple's cloud-managed
distribution certificate, and uploads it to App Store Connect. A few minutes after the run
finishes it appears in the TestFlight app on your phone. You can also start a
run by hand from the Actions tab (**TestFlight** → **Run workflow**), but only
from `main`: the upload is skipped on any other branch.

The MacBook must be awake and online with its runner running; until then the
upload waits in the queue. It needs Xcode, but no signing certificate or Xcode
account. One-time setup is about 20 minutes in Apple's and GitHub's web UIs.

## 1. Apple Developer Program

Enroll at <https://developer.apple.com/programs/enroll/> (US$99/year; approval
can take a day or two). Then sign in at <https://developer.apple.com/account>
and accept any pending license agreements. The Account Holder must do this, or
cloud signing fails with a vague permissions error.

Copy your **Team ID** from Membership details (10 characters, like `A1B2C3D4E5`).

## 2. App Store Connect API key

1. Open <https://appstoreconnect.apple.com/access/integrations/api>.
2. Under **Team Keys** click **+**. Name `GitHub Actions`, access **Admin**.
   App Manager is not enough: cloud signing needs to create a distribution
   certificate on the first run.
3. Download the `.p8` file. Apple allows the download **once**.
4. Copy the key's **Key ID** and the page's **Issuer ID**.

## 3. Bundle ID and app record

Register the bundle ID first; the New App form only lists registered ones.

1. <https://developer.apple.com/account/resources/identifiers/list> → **+** →
   **App IDs** → **App**. Description `Macros`, **Explicit** bundle ID exactly
   `com.dantran.macrotracker`, no capabilities → **Register**. It must match
   `PRODUCT_BUNDLE_IDENTIFIER` in `ios/project.yml`; change both or neither.
2. <https://appstoreconnect.apple.com/apps> → **+** → **New App**.
3. Platform iOS. Name must be unique on the App Store; `AI Macro Tracker` with a
   suffix if needed. Primary language English. Bundle ID: the one from step 1.
   SKU anything, e.g. `macros`.

The App Store Connect API can't create app records, so this step stays manual.

## 4. GitHub secrets

Repository → **Settings** → **Secrets and variables** → **Actions** →
**New repository secret**, four times:

| Secret | Value |
| --- | --- |
| `APPLE_TEAM_ID` | Team ID from step 1 |
| `APP_STORE_CONNECT_KEY_ID` | Key ID from step 2 |
| `APP_STORE_CONNECT_ISSUER_ID` | Issuer ID from step 2 |
| `APP_STORE_CONNECT_PRIVATE_KEY` | Entire contents of the `.p8` file, `BEGIN` and `END` lines included |

## 5. First run

Actions tab → **TestFlight** → **Run workflow**. A quick Linux check runs first
and stops with a plain message if App Store Connect has no app for the bundle ID
(step 3) or rejects the key. The first full run takes 10 to 15
minutes: Xcode creates the distribution certificate and
profile for the bundle ID from step 3. Later runs are a few minutes.

Meanwhile in App Store Connect open the app → **TestFlight** → **Internal
Testing** → **+**. Name the group, leave **Enable automatic distribution** on,
add yourself as a tester. Apple emails you when the build finishes processing.

On the iPhone: install **TestFlight** from the App Store, open the invitation
email, install the build. On first launch enter the Worker URL and token from
`server/README.md`. Internal builds work for 90 days; every new upload shows up
in TestFlight as an update.

## Versions

`MARKETING_VERSION` (the `0.1.0` people see) lives in `ios/project.yml`. The
build number is the GitHub Actions run number, so each upload is unique with no
commit needed. Bump `MARKETING_VERSION` when it feels like a new release.

Until the secrets are set, the TestFlight run passes with an "upload skipped"
notice and nothing is built. If only some of the four are set, or one is
misnamed, the run fails and names the missing ones.

## When it fails

Download the `xcodebuild-logs` artifact from the failed run, or ask Claude to
read the run. Common causes:

- **No signing certificate / cloud signing permission denied**: key is not
  Admin, or the Account Holder has unaccepted agreements.
- **No profiles for 'com.dantran.macrotracker'**: bundle ID in App Store
  Connect does not match `ios/project.yml`.
- **ITMS-90704 missing app icon**: the 1024x1024 PNG in
  `ios/MacroTracker/Assets.xcassets/AppIcon.appiconset` is missing or has alpha.
- **ITMS-90725 SDK too old**: Apple raised the minimum SDK past the
  MacBook's Xcode. Update Xcode there and re-run.
- **Redundant binary upload**: a build with this number already exists. Re-run
  the workflow; a fresh run gets a fresh number.

## Fallback: your own certificate

If cloud signing refuses, create an **Apple Distribution** certificate and an
**App Store** provisioning profile in the developer portal, store them
base64-encoded as secrets, import them into a temporary keychain in the
workflow, and switch to `CODE_SIGN_STYLE=Manual` with
`PROVISIONING_PROFILE_SPECIFIER` set to the profile name. Try cloud signing
first; it needs no certificate handling at all.
