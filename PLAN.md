# Philippine Lotto Guide — Development Plan

**Version:** 1.0  
**Date:** November 15, 2026  
**Product:** Independent Philippine lottery information and number-generation companion (not affiliated with PCSO)  
**Platforms:** Android and iOS

## 1. Product Vision

Build a polished, easy-to-use mobile companion for PCSO lotto information: current results, complete draw schedules, a random Lucky Pick generator, saved picks, historical draw browsing, and optional draw/result notifications. The application **does not sell tickets, take wagers, or promise predictions**.

### Product principles
- Accuracy before speed. Label provisional results and show source and updated timestamp.
- Never claim random number combinations increase chances of winning.
- Preserve game-specific formatting, especially leading zeros for digit games.
- Explicitly state the app is independently operated and is **not affiliated with or endorsed by PCSO**.
- Use Philippine Time (`Asia/Manila`) everywhere for draw dates and times.

## 2. Scope: Supported Games and Normal Draw Schedule

| Game | Days | Normal time (PHT) | Lucky Pick rule |
|---|---|---|---|
| Lotto 6/42 | Tue, Thu, Sat | 9 PM | Six **distinct** numbers, 1–42 |
| Mega Lotto 6/45 | Mon, Wed, Fri | 9 PM | Six distinct numbers, 1–45 |
| Super Lotto 6/49 | Tue, Thu, Sun | 9 PM | Six distinct numbers, 1–49 |
| Grand Lotto 6/55 | Mon, Wed, Sat | 9 PM | Six distinct numbers, 1–55 |
| Ultra Lotto 6/58 | Tue, Fri, Sun | 9 PM | Six distinct numbers, 1–58 |
| 6D Lotto | Tue, Thu, Sat | 9 PM | Six ordered digits, 0–9; repeats permitted |
| 4D Lotto | Mon, Wed, Fri | 9 PM | Four ordered digits, 0–9; repeats permitted |
| 3D Lotto | Daily | 2 PM, 5 PM, 9 PM | Three ordered digits, 0–9; repeats permitted |
| 2D Lotto (EZ2) | Daily | 2 PM, 5 PM, 9 PM | Two ordered numbers, 1–31; repeats permitted |

These are **normal schedules**, not a guarantee of an upcoming draw. Allow admin overrides for holidays, cancellations, delays, and exceptional schedules. Confirm changes using official advisories.

## 3. Data Sources and Live-Results Strategy

### Primary near-live JSON feed (third party)
- `https://lottotayo.ph/data/latest.json`
- Publisher describes the endpoint as no-auth, CORS-enabled and refreshed every few minutes.
- It contains latest draws for multiple games, with `pending` flag on early digit results.
- Requires attribution per provider documentation: **Results by Lotto Tayo** linking to `https://lottotayo.ph`.
- Treat this as a **near-live third-party feed**, not a guaranteed real-time or official PCSO API.

### Secondary historical/result source
- GitHub: `https://github.com/kimken147/pcso-results-data`
- Per-game JSON data in `data/results/`; `data/pending.json` for provisional early draws.
- Dataset mirror: `https://huggingface.co/datasets/lottotayo/pcso-lotto-results` (CSV/Parquet, updated daily according to publisher).
- Check actual license terms, request limits, attribution, and reliability before production use.

### Official authority
- `https://www.pcso.gov.ph/searchlottoresult.aspx`
- PCSO's published results take precedence if sources disagree.
- Do **not** attempt to evade anti-bot restrictions, access controls, or rate limits. If an official machine-readable channel or data-sharing arrangement becomes available, prefer it.

### What “live” means in the app
- **Upcoming**: draw expected under the configured schedule.
- **Awaiting results**: time has passed but source has no new result.
- **Preliminary**: third-party source says `pending: true`; label clearly and don't treat as verified.
- **Published (third-party)**: source has a non-pending result; source attribution and timestamp displayed.
- **Verified against official record**: separately confirmed with authoritative PCSO published results.
- **Delayed / unavailable**: ingestion cannot confirm new data. Show last-known valid data and a clear stale-data banner.

Never mark `pending: false` alone as proof of independent official verification. Keep `source_status` distinct from `verification_status`.

## 4. Tech Stack

| Layer | Recommended technology |
|---|---|
| Mobile | React Native + Expo + TypeScript + Expo Router |
| Backend | Spring Boot 3.x, Java, REST APIs |
| Database | PostgreSQL (local or managed) |
| Jobs | Spring `@Scheduled` / Quartz (production: durable scheduler) |
| HTTP ingestion | Spring WebClient with timeouts and retry/backoff |
| Cache | PostgreSQL initially; Redis optional if traffic grows |
| Notifications | Expo Push Notifications; FCM/APNs as appropriate |
| Admin | Lightweight web admin to inspect ingestions, set schedule overrides, and reconcile results |
| Monitoring | Health checks, structured logs, error alerts, source freshness metrics |

This can run independently of any existing company system. Do not share unrelated production credentials or databases.

## 5. Application Information Architecture

**Tab navigation:** Home · Draws · Lucky Pick · Results · Saved

### Home
- Next draw countdown (PHT), with scheduled game names.
- Today's draw timeline for 2 PM, 5 PM, 9 PM.
- Latest results by game, including timestamp/status/source.
- Highlight favorites and optional jackpot display.
- Clearly show if results are old, preliminary, or awaiting publication.

### Draws
- Week/day calendar, filter by game, draw times, upcoming dates.
- Optional reminders; holidays and exceptions displayed.
- Countdown calculated against the device time and authoritative timezone.

### Lucky Pick
- Choose 6/42, 6/45, 6/49, 6/55, 6/58, 6D, 4D, 3D, or 2D.
- Use a cryptographically secure random source when available.
- For 6-of-N: sample six **unique** integers uniformly without replacement; display sorted for readability.
- For digit games: generate independent ordered digits 0–9, preserving leading zeros; repeat digits allowed.
- Regenerate, copy, save to local storage, and tag for a specific draw.
- Explain that all valid combinations are equally likely; no predictions or guaranteed wins.

### Results
- Latest all-games view, detail screens, game/date filters.
- Winning combination, jackpot if published, winners if published, verification status.
- Historical draws with pagination; share results as text.
- Result matching against saved picks, avoiding unsupported prize claims or false wins.

### Saved
- Saved picks with selected game and optional draw date.
- Optional ticket organizer with manual entries (not official ticket validation).
- Result comparison with explicitly labeled informational status.
- Delete/export data; privacy-first defaults.

### Settings
- Favorite games, notifications and quiet hours, timezone, source disclosures, attribution, privacy terms, and disclaimers.
- Optional budget tracking and responsible-play information.

## 6. Backend Data-Ingestion Flow

```text
Third-party latest.json / GitHub JSON
               |
      Scheduled ingestion job
               |
   HTTP fetch with ETag/timeouts
               |
    Parse + strict schema validation
               |
  Normalize game/date/time (PHT)
               |
  Reject invalid or conflicting rows
               |
    UPSERT immutable draw identity
               |
   PostgreSQL + source audit trail
               |
       Own REST API / cache
               |
      Mobile app refresh/push
```

### Polling policy
1. Poll at a modest baseline interval, e.g., every 15–30 minutes outside normal draw windows.
2. Around 2 PM, 5 PM and 9 PM, poll approximately every 3–5 minutes until fresh data arrives; use jitter and HTTP caching to avoid unnecessary traffic.
3. After a result appears, perform a second fetch/check before emitting push notifications.
4. Historical dataset sync once daily, with reconciliation of updates/corrections.
5. Apply exponential backoff on 429/5xx responses; do not bypass blocks or rate limits.
6. Ingest each game/draw independently; one failure must not block the others.
7. Alert admins on stale feeds, contradictions, missing draws, parser errors, and corrections.

### Validation rules
- Identity key: `(game_code, draw_date, draw_time_pht)`; use a unique DB constraint.
- Six-number games: exactly six integers in range, all unique.
- Digit games: exact required digit count, ordered strings or arrays of digits; preserve zeroes.
- Draw date/time must be plausible for the game schedule or explicitly overridden.
- Jackpot and winners must be nonnegative **when provided**; missing is `null`, not zero.
- Keep raw source payload, retrieval time, provenance and hash for traceability.
- Updates to prior results require audited revision; notify impacted users if necessary.

## 7. Suggested Database Tables

```text
games(id, code, display_name, category, count, max_number, active)
draw_schedule(id, game_id, day_of_week, local_time, timezone)
schedule_overrides(id, game_id, draw_date, status, new_time, notes, source_url)
draw_results(id, game_id, draw_date, draw_time, numbers_json,
             jackpot_amount, winner_count, source_status,
             verification_status, first_seen_at, updated_at)
result_sources(id, result_id, provider, source_url, retrieved_at,
               payload_hash, raw_payload_json)
ingestion_runs(id, provider, started_at, finished_at, status,
               records_added, records_updated, error_message)
saved_picks(id, user_or_device_id, game_id, numbers_json, target_draw_date,
            target_draw_time, created_at)
notification_preferences(id, user_or_device_id, game_id,
                         notify_before_draw, notify_on_results)
push_devices(id, user_or_device_id, expo_push_token, updated_at)
```

MVP alternative: store saved picks locally and postpone user accounts/push token tables. Include appropriate retention policies and security controls for any personal data.

## 8. Proposed REST API

```http
GET /api/v1/games
GET /api/v1/schedules?week=2026-11-16
GET /api/v1/draws/upcoming
GET /api/v1/results/latest
GET /api/v1/results/latest?game=6-55
GET /api/v1/results?game=6-55&from=2026-11-01&to=2026-11-30&page=0
GET /api/v1/results/{id}
GET /api/v1/status/sources
POST /api/v1/picks/check            # optional server-side match
```

Keep the backend's API response consistent:

```json
{
  "game": "6-55",
  "date": "2026-11-14",
  "drawTime": "21:00",
  "timezone": "Asia/Manila",
  "numbers": ["01", "12", "23", "34", "45", "55"],
  "jackpot": null,
  "winners": null,
  "source": "Lotto Tayo",
  "sourceStatus": "published_third_party",
  "verificationStatus": "unverified_officially",
  "sourceUpdatedAt": null,
  "retrievedAt": "2026-11-14T22:00:00+08:00"
}
```

**Example payload only, not actual winning numbers.**

## 9. AI: Optional, Not a Core Dependency

- Do **not** use an LLM to invent, predict, or verify winning numbers.
- AI-assisted OCR may extract information from authorized source images as a fallback; require validation and human review for uncertain fields.
- Optional plain-language explanations of historical frequencies, with visible warnings that past draws do not influence a fair next draw.
- No AI API key is needed for ordinary JSON results, schedules or Lucky Picks.

## 10. UX / Brand Direction

- Clean and minimalist, polished consumer-finance-style interface.
- Navy and white with restrained orange highlight; consistent typography and generous spacing.
- Strong visual hierarchy for game name, draw date, numbers, results status.
- No PCSO logo or implied government affiliation.
- Display the provider's required attribution and links; obtain permission where appropriate.
- Accessible type sizes, screen-reader labels, loading skeletons, offline/stale/error states.

## 11. Security and Reliability

- Use HTTPS; validate remote JSON rather than trusting it.
- Protect admin endpoints with authentication and role-based authorization.
- Never store API keys in the mobile app; use server environment secrets.
- Apply request limits, schema constraints, database backups, migration tooling, and operational logging.
- Do not expose personally identifiable saved picks without authentication.
- Avoid automated collection methods that circumvent access protections.
- Review mobile app-store rules and Philippine legal requirements before release, especially around lottery-related branding/notifications and avoiding betting functionality.

## 12. Build Phases

### Phase 1 — Foundation
- [ ] Bootstrap React Native Expo application with TypeScript and Expo Router.
- [ ] Create reusable navigation, components, theme and screen shells.
- [ ] Define game configuration and validate Lucky Pick algorithms.
- [ ] Seed verified normal draw schedule in Asia/Manila timezone.

### Phase 2 — Data service
- [ ] Bootstrap independent Spring Boot API and PostgreSQL schema.
- [ ] Implement `latest.json` adapter; log requests, parse safely and validate.
- [ ] Persist results and source metadata through idempotent upserts.
- [ ] Build source freshness and preliminary/verified state model.
- [ ] Add GitHub/dataset fallback with source discrepancies surfaced, not silently overwritten.
- [ ] Expose public read-only results/schedule endpoints.

### Phase 3 — Core mobile features
- [ ] Home dashboard with newest results and source timestamps.
- [ ] Weekly draw calendar and upcoming draw countdown.
- [ ] Lucky Pick generator for all nine game types.
- [ ] Saved picks in local storage.
- [ ] Results list, game filters and draw details.
- [ ] Compare saved picks against published numbers.

### Phase 4 — Production safeguards
- [ ] Handle offline, provisional, missing, corrected and stale results.
- [ ] Implement admin corrections, source auditing, schedule overrides.
- [ ] Add monitoring, retries, duplicate prevention and tests.
- [ ] Add provider attribution, legal disclaimers and privacy information.
- [ ] Validate on real iOS and Android devices.

### Phase 5 — Optional enhancements
- [ ] Push alerts for subscribed games after source update.
- [ ] Historical result visualizations and statistics (nonpredictive).
- [ ] Cloud sync for user saved picks, with accounts only if warranted.
- [ ] Manual ticket entry and optional budget controls.
- [ ] AI OCR fallback with authorized images and review controls.

## 13. Acceptance Criteria

1. Each supported game has the correct pick format, count and valid number range.
2. A draw ingests at most once per identity unless audited as a correction.
3. Latest results appear once third-party data is published; the app makes no instantaneous-live guarantee.
4. Early `pending` results are visibly **preliminary**, never shown as officially verified.
5. Source URL/label and freshness are visible in every result detail.
6. Network outages show the last known result and its timestamp without fabricating a new draw.
7. Scheduled jobs honor 429/rate limiting and do not bypass access controls.
8. App contains no wager, ticket purchase or paid-number-prediction mechanism.
9. Attribution and non-affiliation notices are present.
10. Tests cover leading zeros, six-number uniqueness, draw-date identity, timezone and corrections.

## 14. References

- Lotto Tayo's documented latest JSON: https://lottotayo.ph/widget
- Latest JSON endpoint: https://lottotayo.ph/data/latest.json
- Third-party GitHub feed: https://github.com/kimken147/pcso-results-data
- Historical data: https://huggingface.co/datasets/lottotayo/pcso-lotto-results
- Official PCSO results: https://www.pcso.gov.ph/searchlottoresult.aspx

> **Production caution:** Data feeds and schedules can change. Verify provider uptime, terms, acceptable use and exact data shapes before building your parser; official PCSO records control in case of discrepancies.
