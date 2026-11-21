Pint's Button Bin v1.0 - all your minimap buttons in one place
(WoW Classic Era / Hardcore / Forever)

REQUIRES
  Nothing. Standalone.

INSTALL
  Unzip so the folder sits at:  World of Warcraft\_classic_era_\Interface\AddOns\PintsButtonBin
  (or _forever_ for WoW Forever). Restart the game.

WHAT IT DOES
  Clears the clutter from around your minimap: every add-on's minimap button is gathered into one small
  bag button, and clicking it opens a neat grid with all of them, ready to use.
  - Finds add-on minimap buttons on its own, including every add-on that uses LibDBIcon, and keeps
    looking as new ones appear.
  - Leaves Blizzard's own minimap pieces alone (clock, calendar, tracking, mail, queue status).
  - Ignores map pins, arrows and other overlays that aren't real buttons.
  - Every button at full brightness in the bin, even ones that normally fade until you hover the minimap.
  - A count on the bin of how many buttons it holds.

HOW TO USE
  Click the bin: show or hide the buttons.     Right-click: options.
  Middle-drag or Alt-drag: move the bin (it remembers where).

OPTIONS
  Close the grid after clicking a button, open it on hover, buttons per row, spacing, size,
  "Look again" for late-loading add-ons, and "Reset position".

CHOOSING WHAT GOES IN
  /pmb list               what's collected
  /pmb include <name>     collect a button it missed
  /pmb ignore <name>      leave a button on the minimap
  /pmb unignore | uninclude <name>, /pmb unignoreall | unincludeall   undo
  (Hover a button with /fstack to see its name.)  /pmb off-mbb switches off MinimapButtonButton.

FEEDBACK
  Report a bug or suggest an idea: https://github.com/Pints-Addons/PintsButtonBin/issues
  Source code: https://github.com/Pints-Addons/PintsButtonBin
