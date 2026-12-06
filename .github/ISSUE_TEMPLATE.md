## If you're experiencing a problem integrating Siren into your app, please provide the following information when posting a new issue:

- **Are you using the [latest version](https://github.com/ArtSabintsev/Siren/releases) of Siren?**: 
- **What is your app's Bundle ID?**: 
- **When was the latest version of your app published to the App Store?**: 
- **Is your app published in the US App Store? If not, what App Store is it published in?**:
- **Does Siren work if you plug your app's `BundleID` (and `APIManager(country:)`, if necessary) into the Example app?**:

---

## Before posting an issue, please make sure your issue has not already been resolved or answered elsewhere.

### Common Issue #1:
> "[Siren Error] Error retrieving App Store data as the JSON results were empty. Is your app available in the US? If not, set `APIManager`'s `country` parameter to fix this error."

Check if your app is available in the US App Store, otherwise configure `Siren.shared.apiManager = APIManager(country: ...)` when setting up Siren.

### Common Issue #2:
> "Support for macOS App Store."

Siren does not and will not support the macOS App Store.

### Common Issue #3:
> "Support for prompting TestFlight users to update to the newest beta build."

Siren does not support this functionality. There is no publicly accessible TestFlight API akin to that of the public App Store API that Siren can utilize to provide this functionality.

# Please delete this text before submitting a new issue.
