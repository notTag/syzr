# PRD: Pay what you want for SYZR, through Stripe (Ticket #19)

Branch: `t19-create-a-pay` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t19`
Status after PRD: → Design (menu item and copy), then Development

## 1. What we're building

A **Support SYZR…** item in the menu bar menu. It opens a Stripe-hosted page in the browser where
the user picks an amount and pays once. The same link appears in the notes of every release.

SYZR stays free with every feature, whether or not anyone pays.

## 2. Who it's for

- **Happy users** who want to give something back.
- **People downloading a release**, who see that the app is free and how to support it.
- **The owner**, who gets a way to be paid without running a backend.

## 3. Problem it solves

There is no way to pay for SYZR today: no link in the app or the release notes. The usual fixes
(license keys, accounts, checkout in the app) would add a server and get in the way of users of a
free app. A hosted link avoids both.

Expect little income. The ticket cites elementary OS, where about 99.9% of downloads paid nothing.
This is a way to say thanks, not a revenue plan.

## 4. Decisions

| Question | Decision | Why |
|---|---|---|
| Price to use the app | $0, all features | Close competitors are free, and a paid floor needs license checks. |
| Amounts when paying | $10 suggested, $3 minimum, USD, one-time | Card fees take about 6% of $10 and 13% of $3. Reasoning and sources are in the ticket. |
| Maximum amount | Stripe's default ($10,000) | No reason to change it. A mistyped amount can be refunded. |
| Payment method | Stripe Payment Link, "Customers choose what to pay" | No SDK, server, webhook or key in the app. |
| Where in the app? | The menu only, even after #15 adds an About section | One place is enough, and About in #15 excludes links. |
| Link not created yet | Merge with a placeholder and test with a Stripe sandbox link in `.env`. `release.sh` refuses to release until ticket #20 adds the live link | Going live waits on the owner. Nothing is published yet, so no user sees the placeholder. |
| Tracking | None. The app opens the plain link with no added parameters | Nothing identifies the user or their install to Stripe. |

## 5. How it works

### 5.1 Menu item (`Sources/Syzr/StatusMenu.swift`)
- Title: `Support SYZR…`. Default tooltip: "SYZR is free. Pay what you want to support it."
- Position: directly above Quit SYZR, in the same group, after the last separator.
- Always visible and enabled, with no shortcut, badge or checkmark.
- Clicking it calls `NSWorkspace.shared.open` with the link, the same way
  `openAccessibilitySettings()` opens System Settings.
- The link is one `private static let` URL constant next to `accessibilitySettings`. It appears
  nowhere else in the app's code.
- SYZR does not know whether the user paid. Nothing in the app changes afterwards.
- Offline, or if the link is deactivated, the browser or Stripe shows the message. SYZR adds none.

### 5.2 Stripe page (set up by the owner, see §7)
- Product name: `SYZR — pay what you want`
- Draft description: "SYZR is free, with every feature included. If it helps you, pay what you want
  to support its development. Paying is optional and unlocks nothing extra."

### 5.3 Release notes (`scripts/release.sh` and `docs/RELEASING.md`)
- The publish command is written in **both** files. `release.sh` prints the one that actually gets
  copied, so both need the change.
- Add `--notes` next to `--generate-notes`. `gh` puts that text above the generated notes.
- Draft text: "SYZR is free. If it helps you, you can pay what you want to support it: <link>"
- The printed command must still work when pasted into a shell. Check the quoting.
- `RELEASING.md` also says where the link lives (the three files) and that it must be a live link.

### 5.4 Copy rules
- Say the app is free and paying is optional.
- Say "support" or "pay what you want". Do not say "donate", "donation", "tax-deductible" or
  "charity": SYZR is not a charity, and Stripe has separate rules for donations.
- No guilt, urgency, goals or payment counts.

## 6. Acceptance criteria

1. The menu shows Support SYZR… directly above Quit SYZR.
2. Clicking it opens the live Stripe page in the default browser.
3. The page shows $10 filled in, lets the user change it, rejects less than $3, and charges once in USD.
4. Every feature works the same for everyone. There is no nag, popup, countdown, license key or
   locked feature.
5. The app has no Stripe key, SDK, card handling, payment tracking or network code of its own.
6. The link is defined once in the app's code, with no added query parameters.
7. The command printed by `release.sh` and the one in `docs/RELEASING.md` both put the support text
   and link in the release notes.
8. All copy follows §5.4.
9. `feature-map.md` lists the menu item and the release note link.
10. `scripts/test.sh` still passes. No new unit test is needed: there is no logic to test.

**Manual check, on the sandbox for #19 and on the live page for #20:** run the bundled app, click the item, and confirm 2 and 3 on the page.
For #20, confirm it is a live page, not a test-mode one. Paste the printed `gh` command after `echo` to check
its quoting without publishing.

## 7. Owner setup (moved to ticket #20, blocks the first release)

1. Activate a Stripe account for live payments.
2. Choose the public business name and support email. Stripe shows them to people who pay.
3. Read Stripe's [tips and donations requirements](https://support.stripe.com/questions/requirements-for-accepting-tips-or-donations).
   The page content did not load for the ticket or this PRD, so this is **not verified**.
4. In the Dashboard, create a Payment Link with "Customers choose what to pay", using §5.2 and the
   amounts in §4.
5. Add the live link to ticket #20. The link is public and safe to commit. API keys are not, and
   SYZR needs none.

## 8. Risks

- **The link is built into every release.** Old versions keep opening it, so keep the same link
  active. If it must be retired, Stripe lets you set a custom message on a deactivated link: use it
  to point to the new one.
- **Amounts.** Before changing them later, check in the Dashboard that the link's address stays the
  same. Not verified here.
- **Tax.** Payments may count as income or taxable sales. Not researched.
- **Merge conflict with #15**, which edits the same menu. Keep both changes: after #15, Support
  SYZR… still sits directly above Quit.

## 9. Out of scope

- A paid floor, Pro tier, license keys or locked features
- Recurring support (Stripe's pay-what-you-want pricing does not allow it) or GitHub Sponsors
- A website, checkout inside the app, supporter badges or payment reminders
- Links in the Settings window or About
- Mac App Store distribution
- Prices set in currencies other than USD

## 10. For Design

Settle the item's title, tooltip and position, and polish the three pieces of copy (tooltip, Stripe
description, release note) within §5.4. No new window or icon is needed.

## 11. Sources

- [Create a payment link](https://docs.stripe.com/payment-links/create): suggested, minimum and maximum amounts; $10,000 default maximum
- [Pay what you want](https://docs.stripe.com/payments/checkout/pay-what-you-want): no recurring payments, promo codes or other line items
- [Share a payment link](https://docs.stripe.com/payment-links/share) and [Customize](https://docs.stripe.com/payment-links/customize): deactivation and its custom message
- Pricing research: ticket #19, "Sources"
