# PRD: Switch Support SYZR to the live Stripe Payment Link (Ticket #20)

Branch: `t20-switch-support-syzr` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t20`
Status after PRD: → Development (no UI/UX change, so no Design pass).

**Live Payment Link (owner, 2026-12-15):** `https://buy.stripe.com/00w7sL4pReJD4O207mgjC00` (id `plink_1UmoGaDUtna9y25Tntex3Uat`, the account's only active live link).
Its amounts ($10 suggested, $3 minimum, USD, one-time) were not checked by the PRD agent: Stripe tools here reach only the sandbox. Development checks them on the live page (section 6).

## 1. What we're building

A three-line change: swap the placeholder `https://buy.stripe.com/REPLACE_WITH_LIVE_LINK` for the real live Stripe
Payment Link, so **Support SYZR…** and the release notes take real payments. Ticket #19 built everything else
(see `docs/PRD-ticket-19.md`).

Most of the work is the owner's setup in Stripe. The code change is a find-and-replace.

## 2. Who it's for

- **Users** who click Support SYZR… in a released build and expect a working payment page.
- **The owner**, who cannot publish the first release until `scripts/release.sh` accepts the link.

## 3. Problem it solves

The shipped fallback link is a placeholder. A released build would open a broken page, and `release.sh`
refuses to release while the placeholder is there. This blocks the first public release.

## 4. Decisions

| Question | Decision | Why |
|---|---|---|
| Needs Design? | No | Menu item, copy and amounts don't change (out of scope). |
| How to create the link | Dashboard, or the CLI/API once logged in to live mode | Either works. CLI: a Price with `custom_unit_amount` (preset 1000, minimum 300, USD) on product "SYZR — pay what you want", then a Payment Link with that price, quantity 1. |
| Amounts | $10 suggested, $3 minimum, Stripe's default maximum, USD, one-time | Set in #19; unchanged. |
| Where the URL lives | Hard-coded in the three files below, same URL in each | Same as #19. Payment Link URLs are public and safe to commit; API keys are not. |
| Local dev | Keep using the sandbox via `SYZR_SUPPORT_URL` in `.env` | Unchanged. `.env` exists only in the main checkout, not this worktree. |
| New tests or a shared constant | None | Three literals, guarded by `release.sh`. Not worth an abstraction. |

## 5. How it works

### Owner setup (blocks development)
1. Run `! stripe login` and pick the live account. Today the CLI token has expired and only "East End Systems sandbox" (`acct_1Uly97RctdX4GWIi`, livemode false) is reachable, so no agent can read or create live links.
2. Check the public business name and support email in Stripe. Payers see both.
3. Read https://support.stripe.com/questions/requirements-for-accepting-tips-or-donations in a browser (the page needs JavaScript; the agent could not read it).
4. Create the live Payment Link, "Customers choose what to pay":
   - Name: `SYZR — pay what you want`
   - Description: `SYZR is free, with every feature included. If it helps you, pay what you want to support its development. Paying is optional and unlocks nothing extra.`
   - One-time, USD, $10 suggested, $3 minimum, default maximum
5. Paste the URL into the ticket. A live URL looks like `https://buy.stripe.com/<id>` with no `test_` in it.

### Code change
Replace `https://buy.stripe.com/REPLACE_WITH_LIVE_LINK` with the live URL in:

| File | Location | Role |
|---|---|---|
| `Sources/Syzr/StatusMenu.swift` | line 13, `liveSupportPage` | Fallback when the bundle has no `SyzrSupportURL` |
| `scripts/release.sh` | line 21, `support_link` | Release notes link; line 24 rejects `*REPLACE_WITH_LIVE_LINK*` and `*/test_*` |
| `docs/RELEASING.md` | line 59, `gh release create` example | Docs |

Also reword `docs/RELEASING.md` line 62 ("ticket #20 adds the live one") so it no longer says the link is coming.
Keep the guard on `release.sh` line 24 as is: it still protects against a test link sneaking back in.

Stripe behaviour to know (from Stripe docs): "Customers choose what to pay" links are one-time only, one line item,
quantity 1, no promo codes. Adaptive Pricing is always on for Payment Links, so non-US payers may see a local-currency
amount; the charge is still priced in USD.

## 6. Acceptance criteria

- `REPLACE_WITH_LIVE_LINK` is no longer used as a link in the three files, and all three hold the same live URL. Check: search for `buy.stripe.com` across the repo.
- A bundle built without `.env` (or with `SYZR_SUPPORT_URL` unset) opens the live page from Support SYZR….
- The live page shows $10 filled in, rejects less than $3, and is one-time in USD. No real payment needed.
- `scripts/release.sh` accepts the link: run the line 23–25 `case` guard by hand against the new value, since `--dry-run` skips it.
- `scripts/test.sh` passes.

## 7. Notes and risks

- Released versions keep opening the link they were built with. Never deactivate or delete this Payment Link in Stripe; make a new one and a new release if it must change.
- Tax on payments has not been researched (out of scope, flagged in #19).
- Whether Stripe's tips/donations rules fit this use is unverified until the owner reads the page (step 3).

## 8. Out of scope

- Any change to the menu item, copy or amounts.
- Licenses, subscriptions or a paid tier.
