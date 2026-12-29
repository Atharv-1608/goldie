# Goldie

A golden retriever that lives on your Mac's desktop. Needs macOS 11 or later, on Apple silicon or Intel. It hasn't been tested on an
Intel Mac or on older macOS versions yet.

Build with `./build.sh`, then open `Goldie.app`. The zip to share is in `dist`. The paw icon in the menu bar has the controls.

- Asks before it first appears on your desktop.
- Trots left and right just above the Dock, behind your app windows, slows down, turns to you and sits.
- Lies down and sleeps, completely still, when the Mac has been idle for 5 minutes. You can choose any time from 1 to 480 minutes.
- Comes to the front only for a water or break reminder. Both come every 45 minutes unless you change them.
- Has one switch at the top of the paw menu. Off means no dog and no reminders.

To remove Goldie, choose Quit Goldie from the paw menu and move the app to the Trash.
Its settings are in `~/Library/Containers/local.goldie.desktopdog`, which you can delete too.

Goldie runs in the macOS App Sandbox, with no access to your files, the network or other apps, and needs no permissions.
Settings are stored only on your Mac. All drawing stops while windows cover the dog, while the screen is off, and while
Goldie is switched off.

The word "Goldie" in the welcome window is a picture set in Inter, which has the free SIL Open Font License.
