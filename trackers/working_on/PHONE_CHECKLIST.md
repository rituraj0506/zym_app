# Phone checklist (test APK, app `c421d82`, 29 Dec 2026)

Two phones are best: **O** = owner, **M** = member. The APK uses the live server, so
**use a test gym and your own numbers, not a real gym's members.** About 45 minutes.
Mark each line OK, or write what you saw (a screenshot helps).

## 1. Start
- [ ] Install over the old app: it opens, and you are still logged in (or asked to log in once)
- [ ] First start after the server slept: "Connecting to the server..." instead of an error
- [ ] Turn the internet off, pull to refresh: a plain message, saved data stays

## 2. Owner (O)
- [ ] Plans: add Monthly, change its price, disable it, enable it
- [ ] Add member with a mobile number and no email; "Share login" opens WhatsApp with the text
- [ ] Add an existing member with an end date 5 days from now
- [ ] Import: get the template, fill 2 rows, choose the file, check, import
- [ ] Payments: open one, share the receipt on WhatsApp; no "UNISEX" line on it
- [ ] Check-in QR: set the location at the gym, show or print the QR
- [ ] Send notice to all: M gets exactly **one** notification
- [ ] Back on Home: "Exit the app?" closes the app

## 3. Member (M)
- [ ] First login with the temporary password asks for a new one
- [ ] Scan at the gym: the voice says the name, "Visit 1" shows, Home says "In since ..."
- [ ] Scan again after 5 minutes: "Checked out", Home says "Done for today"
- [ ] Scan somewhere else (over the allowed distance): "You're not at the gym"
- [ ] Voice on scan off: the next scan is silent
- [ ] Change the weekly goal; close and open the app: it is kept
- [ ] "All visits": today's visit with the right times
- [ ] Member with 5 days left: "Plan ends in 5 days", "Message gym" opens the owner's WhatsApp
- [ ] Profile, Payments, "Share receipt": the PDF opens and can be sent
- [ ] The app closed: a notice arrives; tap it, the app opens, the bell shows it
- [ ] Notifications turned off in the phone's settings: the page says so
- [ ] Log out, log in as another member: nothing of the first one is seen

## 4. Two gyms (needs a second test gym)
- [ ] The second gym adds the same number: it asks first, then adds
- [ ] M logs in: chooses a gym; Profile, "Change gym" switches everything

## 5. Look
- [ ] Phone text size at the largest: no text cut off on Home, Profile, Add member
- [ ] A small and a large phone, if you have both
