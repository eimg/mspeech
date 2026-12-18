# Standalone MSpeech

Follow [CONTRIBUTING.md](CONTRIBUTING.md) for preparation and validation. Use a disposable simulator with synthetic notes for routine checks. Follow ~/AGENTS.md on the maintainer’s Mac for developer network access and restoration.

## Keeping tests focused

- Identify the failure a permanent test would catch. Extend a nearby case first. Add a separate test when a distinct risk needs its own setup or diagnosis.
- Prefer fast checks for capture, interruption, journal replay, migrations, model verification, deletion and recovery. Keep coverage for data loss and privacy even when the feature is stable.
- Use UI tests for app integration. Cover standalone model selection and the recorder here. MBoard owns the keyboard, shortcuts and tab integration. Keep an independent smoke check in each app and verify sharing when shared files change.
- Remove temporary screenshots, copy checks and redundant walkthroughs before finishing. Keep store capture and live downloads opt-in. During feature changes, retire superseded tests and update the guide in the same change.
