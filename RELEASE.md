# Adventurer Companion v0.5.0

*The independent successor to Syndicator Gear Viewer.*

## A new beginning

Adventurer Companion is a lightweight, account-wide adventuring companion designed for WoW Forever.

Version 0.5.0 marks the first independent release of Adventurer Companion, establishing the foundation for a much broader range of character management and adventuring features.

All existing Syndicator Gear Viewer functionality has been retained, with all 27 in-game regression tests successfully completed.

## What's new

- Independent addon identity and installation directory.
- New Adventurer Companion branding and shield artwork.
- New minimap and AddOn List icons.
- Independent character metadata and settings storage.
- New `/ac` and `/acdebug` slash commands.
- Independent keyboard shortcuts, DataBroker and Ellesmere UI integration.
- Continued use of Syndicator's existing equipment database without duplicating inventory data.

## Compatibility

- Designed and tested for WoW Forever (interface version 16001).
- Syndicator is required.
- Ellesmere UI is optional.
- Other World of Warcraft clients have not been verified.

## Important information for existing users

Adventurer Companion is a new, independent addon and is not an automatic update to Syndicator Gear Viewer.

To migrate:

1. Completely exit World of Warcraft.
2. Uninstall or disable Syndicator Gear Viewer.
3. Install Adventurer Companion into `Interface/AddOns/AdventurerCompanion/`.
4. Ensure Syndicator remains installed and enabled.
5. Launch the game and type `/ac` or click the new minimap icon.
6. Log into each character at least once to collect supplementary character information.
7. Reconfigure your preferred keyboard shortcuts, minimap settings and DataBroker launchers.

Your existing equipment and inventory information remains available through Syndicator.

Adventurer Companion uses its own SavedVariables and does not modify or delete the original Syndicator Gear Viewer data.

## Coming in future releases

- **Character Exchange:** account-wide item requests, requested quantities and outgoing item queues.
- **Protected Quest Items:** reserve crafted or dropped items required for quest hand-ins, with account-wide tooltip warnings and protection where supported by the game API.
- **Mail Dispatch:** prepare recipient names and attachments while retaining manual Send confirmation.
- **Shared Notes:** reminders and notes accessible across characters.
- **Skills & Training:** compact skill status and trainer information for the selected character.
- **TomTom integration:** click a trainer to activate navigation, where supported.
- **Enhanced DataBroker:** quick access to requests, outgoing items and shared notes.

These features are planned for future releases and are not included in v0.5.0.

Adventurer Companion will continue to prioritise lightweight development, performance and the reuse of existing addon data.

## Community feedback

Thank you to everyone who has downloaded Syndicator Gear Viewer and shared suggestions.

Your feedback has helped shape Adventurer Companion, and further suggestions are always welcome.

**HappyWinMore**

Copyright © 2026 HappyWinMore. All rights reserved.