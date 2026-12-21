# Ellesmere UI Integration

Adventurer Companion supports EllesmereUI Forever window styling, minimap button collector integration and a DataBroker launcher for quick access to your characters' equipment and information.

Ellesmere UI is entirely optional. You can always open or close Adventurer Companion using `/ac`, the minimap button or an assigned keyboard shortcut.

## Enable Ellesmere window styling

1. Open the Ellesmere UI configuration.
2. Under **UI Enhancements**, select **Blizzard Skins+**.
3. Open the **Window Skins** tab and scroll down to **Third-Party Addons**.
4. Enable **Skin Third-Party Addons** and **AdventurerCompanion**.
5. Reload the UI if required.

![Enable Adventurer Companion skin](screenshots/ellesmere-skin-setup.webp)

## Add a quick-access launcher to a DataBar

### Step 1 — Select or create a DataBar

Under **Utility Addons**, select **DataBars**. Choose an existing DataBar, or click **+ New Bar** to create one.

![Select or create a DataBar](screenshots/ellesmere-databar-setup-a.webp)

### Step 2 — Add a Broker Plugin

Click the **+** button at the right of the DataBar block list and select **Broker Plugin** from the menu.

![Add a Broker Plugin](screenshots/ellesmere-databar-setup-b.webp)

### Step 3 — Select the Adventurer Companion broker

Scroll down to the **Broker Plugin** settings. Open the **Plugin** dropdown and select **Adventurer Companion**.

Adjust the icon and text display options to suit your preference.

![Select Adventurer Companion](screenshots/ellesmere-databar-setup-c.webp)

### Step 4 — Using the DataBar launcher

You now have a quick-access launcher for Adventurer Companion on your DataBar.

- **Left-click:** Open or close Adventurer Companion.
- **Right-click:** Open Adventurer Companion settings.

![Working Adventurer Companion DataBar launcher](screenshots/ellesmere-databar-setup-d.webp)

## Minimap button collector

Adventurer Companion supports the Ellesmere minimap button collector.

The minimap button displays the Adventurer Companion gold AC shield icon and provides the same functionality as the DataBar launcher.

- **Left-click:** Toggle Adventurer Companion.
- **Right-click:** Open settings.
- **Mouse hover:** Display the launcher tooltip.

The minimap button can be shown or hidden from Adventurer Companion's settings window.

## Migrating from Syndicator Gear Viewer

Adventurer Companion uses independent Ellesmere skin and DataBroker registration identifiers.

Users migrating from Syndicator Gear Viewer may need to remove their previous DataBar launcher, configure the new Adventurer Companion launcher and enable the new window skin.

---

[Return to the main README](README.md)