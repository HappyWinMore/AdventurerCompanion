# Changelog

## Unreleased — development release candidate (AC-006)

- Add shared character/global/group notes, item explanations, bookmarks and vendor/learned recipe reminders within one attached workspace.
- Add per-character equipment and crafting upgrade review, item requests, outgoing queues and protected quest items.
- Add Skills & Training and optional Polestar, Shortest Path Forever and TomTom navigation.
- Refine linked window movement and Ellesmere shell integration.
- Add a visible note caret, focused ID/link Shift-click handling, simplified navigation and a single recipe/item bookmark action.
- Highlight only the selected inclusion whose attached note is open; allow manually editing valid location bookmarks.
- Clarify optional ForeverDB catalogue availability and refresh.
- Add direct mail-review access, explicit Send Mail tab action, readiness and eligibility diagnostics, and empty-slot readback compatibility. Sending and reconciliation remain explicit player actions.
- Full offline regression and packaging checks; live-client acceptance remains pending. Public version unchanged.

## 0.5.0 — First independent release

- Introduce Adventurer Companion as the independent successor to Syndicator Gear Viewer.
- Establish a new addon directory, repository and distribution identity.
- Introduce new Adventurer Companion branding, shield artwork, minimap icon and AddOn List icon.
- Introduce independent account-wide SavedVariables: `AC_DATA` and `AC_SETTINGS`.
- Introduce new slash commands: `/ac` and `/acdebug`.
- Establish independent keybinding, DataBroker, LibDBIcon and Ellesmere integration identifiers.
- Retain all existing character equipment, talent, profession and settings functionality.
- Continue using Syndicator's existing equipment database without duplicating inventory data.
- Successfully complete all 27 in-game regression tests.
- Establish the foundation for future Adventurer Companion features.

### Planned for future releases

- Character Exchange — account-wide item requests and outgoing item queues.
- Mail Dispatch — prepare recipients and attachments while retaining manual Send confirmation.
- Protected Quest Items — reserve crafted and dropped items required for quest hand-ins, with account-wide warnings and protection where supported.
- Shared Notes — reminders accessible across all characters.
- Skills & Training — compact skill status and trainer information.
- TomTom integration — trainer navigation.
- Enhanced DataBroker — quick access to requests, outgoing items and shared notes.

These planned features are not included in v0.5.0.

---

# Predecessor development history

The following releases belong to Syndicator Gear Viewer, the predecessor to Adventurer Companion. This history is retained to document the development and improvements inherited by the new addon.


## 0.4.0
- Add branded minimap button, enabled by default, and a dedicated settings window.
- Add settings cogwheel and back navigation.
- Add configurable native keyboard shortcut with conflict protection, cancellation and clearing.
- Prevent newly assigned shortcuts from immediately toggling the viewer.
- Standardise minimap and DataBar launcher clicks: left-click toggles the viewer; right-click opens settings.
- Add saved minimap position and visibility preferences.
- Support the Ellesmere minimap button collector and retain existing skin and DataBar integration.
- Bundle LibStub, CallbackHandler-1.0, LibDataBroker-1.1 and LibDBIcon-1.0.
- Update release packaging and required-file verification.

## 0.3.8
- Added source section documentation and updated addon metadata.
- Retained the tested v0.3.7 behaviour.

## 0.3.7
- Automatically select the logged-in character when opening the viewer.
- Make the entire dropdown field clickable.

## 0.3.6
- Detect Forever talent specialisations and point distributions using WoWSims-derived talent definitions.
- Include MIT licence and attribution for the mapping.

## 0.3.5
- Reduce window width and improve the central information layout.
- Align profession names and skill values.

## 0.3.4
- Remove duplicate character name and enlarge dropdown text.
- Improve metadata collection and diagnostics.

## 0.3.3
- Correct character matching for Forever's split character names.

## 0.3.2
- Improve character identity matching.

## 0.3.1
- Remove permanent equipment labels and align equipment columns symmetrically.
- Add diagnostic command and improve data collection.

## 0.3.0
- Add class-coloured character selection, level and supplementary character metadata collection.

## 0.2.0 series
- Character equipment viewer backed by Syndicator data.
- Correct duplicate dropdown arrows with Ellesmere UI enabled.
