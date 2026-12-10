# Open bugs: mobile app (`pilihyuk_mobile`)

Found on 10 December 2026 by reading every file of both repos (not only the diffs). All items are open on `dev`. Items marked "confirmed" were checked in the code by hand, the rest come from reviewers and are not yet checked. The web bugs are in `BUGS.md` of the Django repo.

Grouped by person, then module, then worst first.

# Daffaa

## Auth and Akun (mobile frontend)

[HIGH] Session lost after password change (confirmed)
- Where it lives: `lib/api.dart:36` `sendJson`, used by `lib/screens/account_page.dart`
- How/why it could happen: Django rotates the session cookie on `update_session_auth_hash`. `sendJson` ignores Set-Cookie, so the app keeps the deleted session id. After "Password diganti." every call is anonymous, even after a restart.
- How and where to fix it: In `sendJson` on Android, feed the response's `set-cookie` into `CookieRequest` after a write. Add a test of a password change followed by an authenticated call.

[MEDIUM] Throttle replies show "false Terlalu sering..."
- Where it lives: `lib/models/shelves.dart:2` `apiError`, reached from `account_page.dart:90`
- How/why it could happen: The web throttle body is `{"status": false, "message": ...}`. With no `detail` or `errors`, all map values are joined.
- How and where to fix it: Read `message` before the flat-map fallback. Add an `apiError` test with a `message` body.

[MEDIUM] Dead session restored as logged in
- Where it lives: `lib/screens/data_correction/module_navigation.dart:129` `signOut` (line written by Rayyan)
- How/why it could happen: `signOut` never clears the saved `cookies` pref or `headers['cookie']`. The next cold start reloads the dead `sessionid` and sets `loggedIn = true`, so Shelf Saya fails forever.
- How and where to fix it: Clear both the pref and the header, as `account_page.dart:131` does.

[MEDIUM] Drawer logout leaves logged-in pages under Beranda
- Where it lives: `lib/widgets/left_drawer.dart:84-87` (line written by Jonathan)
- How/why it could happen: `_open` uses `pushReplacement`. After Akun then Shelf Saya, a drawer logout leaves Akun in the stack and Back shows the old name and email.
- How and where to fix it: Use `pushAndRemoveUntil`, as `account_page.dart:139` does.

[LOW] Akun has no back arrow when pushed
- Where it lives: `lib/screens/account_page.dart:174`
- How/why it could happen: It has a drawer but does not use `menuLeading`, so Akun to Shelf Saya to Akun shows only the burger.
- How and where to fix it: Apply `menuLeadingWidth` and `menuLeading()`.

[LOW] Login autofill never saved
- Where it lives: `lib/screens/login.dart:85, 93`
- How/why it could happen: `autofillHints` are set but there is no `AutofillGroup`.
- How and where to fix it: Wrap the form in `AutofillGroup`.

[LOW] Only Inter 400, loaded from the network
- Where it lives: `lib/main.dart:33`
- How/why it could happen: `GoogleFonts.inter().fontFamily` registers one weight and downloads it at runtime. Bold becomes faux bold and offline starts use the system font (unverified on a device).
- How and where to fix it: Bundle the Inter files in `assets/fonts` and `pubspec.yaml`.

[LOW] CSRF fetch on web has no timeout or status check
- Where it lives: `lib/api.dart:29-30`
- How/why it could happen: A slow or non-JSON reply hangs or throws a `FormatException` shown as "Gagal menghubungi server".
- How and where to fix it: Add `.timeout(...)` and check the status before `jsonDecode`.

[LOW] CI release race
- Where it lives: `.github/workflows/build.yml:3-6, 46-49`
- How/why it could happen: Two quick pushes to `main` can both pass `gh release view` and race on `gh release create`. The second job fails.
- How and where to fix it: Add a `concurrency` group.

[LOW] Release identity (known)
- Where it lives: `android/app/build.gradle.kts:19, 36`
- How/why it could happen: The release is debug-signed and keeps the app id `com.example.pilihyuk_mobile`. Each CI APK has a different signature and cannot update the previous one.
- How and where to fix it: Leave it. Uninstall before installing a new build.

## Shelf (mobile frontend)

[MEDIUM] Login always lands on Shelf
- Where it lives: `lib/screens/login.dart:44`, reached from `product_catalog_page.dart:246` and `catalog_actions.dart:272`
- How/why it could happen: After login it calls `pushReplacement(ShelvesPage)`. A guest who tapped "Tambah produk" or "Riwayat lihat" never reaches that screen.
- How and where to fix it: When the page was pushed and `Navigator.canPop(context)`, pop with a result on success. Fall back to Shelf only when it is the root.

[MEDIUM] "Pilih ini", save and delete have no double-tap guard
- Where it lives: `shelf_detail_page.dart:325` `_choose`, `:90` `_delete`, `shelves_page.dart:51` `_toggleSave`
- How/why it could happen: Each tap sends a new request. "Pilih ini" posts a new Decision every time.
- How and where to fix it: Add a busy flag with `finally`, as `_write` and `_duplicate` have.

[MEDIUM] Shelf card button row may overflow (unverified)
- Where it lives: `lib/screens/shelves/shelves_page.dart:602-609`
- How/why it could happen: An unwrapped Row holds "Simpan ke Shelf Saya" or "Hapus dari Shelf Saya" plus "Bandingkan". At 320dp the card is about 256px wide, so any text scale above 1 can overflow.
- How and where to fix it: Use a `Wrap`, or put the TextButton in a `Flexible`. Add a test that builds the saved card at 320 and large text.

[LOW] JSON error body shows an empty list
- Where it lives: `shelves_page.dart:280, 301-307, 446-447`
- How/why it could happen: A 429 or 403 body `{"detail": ...}` makes `data['results']` null. The resulting `TypeError` is not caught, so the page says "Belum ada shelf publik."
- How and where to fix it: Check that the body is a Map with `results`, and set `_failed` otherwise.

[LOW] Failed reload wipes the shelf detail
- Where it lives: `shelf_detail_page.dart:193-196`
- How/why it could happen: One failed reload, for example toggling a compare checkbox offline, replaces the body with the error view and hides the owner actions.
- How and where to fix it: Keep the last good detail and show a toast.

[LOW] Weak 320px tests
- Where it lives: `test/layout_320_test.dart:47-68`
- How/why it could happen: The saved card, Login, Akun and the detail table headers are not covered at large text, and the shelf form test only pumps the page.
- How and where to fix it: Add 320px and text-scale 2 cases for those pages.

# Yasmin

## Katalog (mobile frontend)

[MEDIUM] Editor validates silently
- Where it lives: `lib/screens/product_catalog/catalog_actions.dart:85, 215-237`
- How/why it could happen: The editor is a `ListView`, so off-screen fields are not built. `validate()` returns false and `submit` returns with no toast, so on a 320px phone Simpan does nothing. Fields scrolled out of the cache skip validation and the server answers 400.
- How and where to fix it: Use a `SingleChildScrollView` with a `Column`, or toast the first error. The tests use a 4000px view, so add a small-screen case.

[MEDIUM] Partial Beranda failure hides valid shelves
- Where it lives: `beranda_page.dart:49-69, 169-175`
- How/why it could happen: `shelves` is set before the featured detail call. If only that call throws, one `catch (_)` sets `shelvesFailed`, so the page shows an error card plus unrelated samples and logs nothing.
- How and where to fix it: Catch the detail call separately and keep the valid list. Log the error.

[MEDIUM] `_History` can crash and loses its place
- Where it lives: `catalog_actions.dart:340-405`
- How/why it could happen: `Text(row['product_name'])`, `DateTime.parse(row['viewed_at'])` and `data['page_size']` throw on null or a missing field, giving a red screen. An expired session shows no "Masuk" button, so retry loops. Returning from a product calls `load(1)`, so the user goes back to page 1.
- How and where to fix it: Parse with null-safe helpers, add the login action as the detail page has, and refresh only the changed row.

[LOW-MEDIUM] Lookup 429 handling
- Where it lives: `catalog_api.dart:88-95`
- How/why it could happen: Retry-After is dropped. A 429 without a Map body gets a generic message, and on web an odd body is treated as success and then fails parsing.
- How and where to fix it: Read Retry-After and show the wait. Test a 429 lookup through the UI.

[LOW] Filter sheet opens twice
- Where it lives: `product_catalog_page.dart:123-134`
- How/why it could happen: There is no re-entry guard during `api.filters()` (up to 15 s), so two taps open two sheets. `catch (_)` also hides programmer errors.
- How and where to fix it: Add an `_openingFilters` flag and catch specific exceptions.

[LOW] `mutate()` loses its real message
- Where it lives: `catalog_api.dart:70-74, 207-212`
- How/why it could happen: The CSRF failure is thrown as a `FormatException`, which `catalogErrorText` maps to "Respons server tidak valid". Other errors say "Tidak dapat terhubung".
- How and where to fix it: Use a dedicated exception type with its own message.

[LOW] Beranda navbar may overflow at large text
- Where it lives: `beranda_page.dart:120-137`
- How/why it could happen: An unflexible Row at 320px with text scale about 1.8 or more (estimated, not run).
- How and where to fix it: Wrap the logo in `Flexible` with `FittedBox`, as in the Preferences navbar.

[LOW] Barcode sent untrimmed
- Where it lives: `catalog_actions.dart:130`
- How/why it could happen: A pasted `" 8992...\n"` is sent as is and rejected, with no digits-only check.
- How and where to fix it: Trim and check digits before sending.

[LOW] Rapid taps push two routes
- Where it lives: `product_catalog_page.dart:241-259`
- How/why it could happen: There is no guard on the "Tambah produk" or "Riwayat lihat" icons. The variable `login` is named backwards, and the list reloads even when only History was visited.
- How and where to fix it: Add a busy flag and rename the variable.

[LOW] OFF link accepts one host only
- Where it lives: `product_catalog_page.dart:952-962`
- How/why it could happen: Any host other than `world.openfoodfacts.org` fails with a generic toast.
- How and where to fix it: Allow the `*.openfoodfacts.org` suffix.

[LOW] Beranda flashes on return
- Where it lives: `beranda_page.dart:103, 106-108, 241`
- How/why it could happen: `_reload()` assigns a new future, so the page drops to its skeleton and the scroll position jumps.
- How and where to fix it: Refresh in place and keep the old data while loading.

[LOW] "Muat lebih banyak" can stay forever
- Where it lives: `product_catalog_page.dart:409-419`, `lib/models/product_catalog.dart` (`CatalogProduct.fromJson`)
- How/why it could happen: If a page adds no new items the button stays and does nothing. One product with a non-String name fails the whole page of 12.
- How and where to fix it: Hide the button when no items were added, and parse each product safely.

[LOW] Weak catalog tests
- Where it lives: `test/product_catalog/search_test.dart`, `test/widget_test.dart`, `test/product_catalog/actions_test.dart:56-62`
- How/why it could happen: The search test never asserts the new text. The catalog tests use a fake session returning an empty page. The delete test taps "Hapus" twice and proves only that the sheet appears, not that the delete is sent.
- How and where to fix it: Assert the new text and the sent request. Add tests for the scanner, the 429 UI and `_History`.

# Rafael

## Rekomendasi (mobile frontend)

[MEDIUM] Retry after a failed "Muat lebih banyak" wipes earlier pages
- Where it lives: `lib/screens/recommendations/recommendations_page.dart:204`, with `:56-59` (blame shows the 9 December Figma restyle commit)
- How/why it could happen: After pages 1 and 2 load and page 3 fails, "Coba lagi" calls `_load(_page)` with `more: false`, which clears `_earlier` and `_voted`. The list then shows only page 3.
- How and where to fix it: Retry with `more: true` when the failed load was a load-more. Add a test.

[LOW] Return from detail resets to page 1
- Where it lives: `recommendations_page.dart:61-68` (`_open`, blame shows the restyle commit)
- How/why it could happen: `_open` always calls `_load(1)` after the detail page closes, so loaded pages and scroll position are lost even if nothing changed.
- How and where to fix it: Skip the reload, because the detail's `_vote` already updates the item.

[LOW] Detail retry shows no spinner
- Where it lives: `recommendation_detail_page.dart:90-94`
- How/why it could happen: `FutureBuilder` keeps the old error across a new future, so `hasError` stays true while reloading.
- How and where to fix it: Check `connectionState` before `hasError`.

[LOW] Untested paths
- Where it lives: `test/recommendations_test.dart`
- How/why it could happen: List voting (`RecommendationCardVotes`, `_voted`, `_voting`) and the load-more retry are never exercised.
- How and where to fix it: Add tests that tap the list's vote buttons and retry after a failed load-more.

# Rayyan

## Koreksi (mobile frontend)

[MEDIUM] No back guard during submit or review
- Where it lives: `lib/screens/data_correction/correction_form_page.dart:153-207`, `review_page.dart:75-113`
- How/why it could happen: Back during the POST (up to 20 s) unmounts the form. The result never shows, the user resubmits, and a duplicate pending correction is created. During review, a PATCH skips `pop(true)`, so the list keeps a card that was already reviewed.
- How and where to fix it: Wrap both in `PopScope(canPop: !_sending)`, as the recommendation pages do.

[MEDIUM] Initial load has no timeout
- Where it lives: `data_correction_page.dart:77`
- How/why it could happen: `request.get` has no timeout, unlike every other call here. On a stalled connection the loading view is not scrollable and has no retry.
- How and where to fix it: Add a timeout and show the existing error view with a retry.

[MEDIUM] No back arrow when pushed
- Where it lives: `data_correction_page.dart:162-179`, pushed from `shelf_detail_page.dart:298` ("Buka Antrean Data")
- How/why it could happen: It has a drawer and no `leading`, so Flutter shows only the burger.
- How and where to fix it: Apply `menuLeadingWidth` and `menuLeading()` from `lib/widgets/menu_leading.dart`.

[LOW] Repeated taps stack sheets and pages
- Where it lives: `data_correction_page.dart:129-154`, `module_navigation.dart:64-91`
- How/why it could happen: `_ensureLoggedIn` awaits `_loadViewer()` (up to 20 s) with no guard or feedback, so repeated taps stack login sheets or form pages.
- How and where to fix it: Add an in-flight flag.

[LOW] A parse `TypeError` leaves `_sending` stuck
- Where it lives: `correction_form_page.dart:198`, `review_page.dart:91`, `data_correction_page.dart:123`
- How/why it could happen: Only `ApiError` is caught. `fromJson` can throw `TypeError`, which leaves the button disabled. A bad `created_at` shows "server problem" even though the write succeeded. It needs a server contract break to happen.
- How and where to fix it: Catch all errors, reset `_sending` in `finally`, and parse defensively.

[LOW] "Coba lagi" snackbar action can run on a disposed state
- Where it lives: `correction_form_page.dart:243-247`
- How/why it could happen: The snackbar outlives the page. Tapping the action after Batal runs `_submit` on disposed controllers and throws a null-check error.
- How and where to fix it: Drop the action, or clear the snackbars in `dispose`.

[LOW] Moderation shows old rows under the new tab
- Where it lives: `moderation_page.dart:117-133, 195-211`
- How/why it could happen: `_selectTab` sets `_tab` at once while the `FutureBuilder` still holds the old data. "Semua pengajuan" briefly shows old Antrean rows with live Review buttons.
- How and where to fix it: Clear the data or show a loading state on tab change.

[LOW] Expired session on Moderasi has no login sheet
- Where it lives: `moderation_page.dart:141-154`, opened from `account_page.dart:254`
- How/why it could happen: `_forbidden` shows "Sesi berakhir" with only "Kembali", because `ModuleSession` is attached only by `DataCorrectionPage`.
- How and where to fix it: Offer the login sheet or send the user to Login.

[LOW] Changing the field dropdown keeps the old text
- Where it lives: `correction_form_page.dart:445-449`
- How/why it could happen: The value box and `_serverErrors` are not cleared. A "3" typed for NOVA silently becomes a sodium proposal after switching the field.
- How and where to fix it: Clear the value and errors in the dropdown's `onChanged`.

[LOW] Narrow-layout tests run at 360, not 320
- Where it lives: `test/data_correction_layout_test.dart:151`, `test/data_correction_test.dart:371`
- How/why it could happen: `DataCorrectionPage` is only checked at 360dp with 1.3 text scale.
- How and where to fix it: Run the layout tests at 320 with text scale 2.

# Jonathan

## Preferensi (mobile frontend)

[LOW] Decision card shows UTC dates
- Where it lives: `lib/screens/preferences/decision_history_page.dart:700-704, 754`
- How/why it could happen: `createdAt` is parsed as UTC and rendered with `date.day` and `date.month` without `toLocal()`, so a decision at 05:00 WIB shows the previous day. The filters are also UTC, and a model comment says that is intentional.
- How and where to fix it: Call `toLocal()` on the card. Decide whether the filters should follow.

[LOW] File-save error says "check your connection"
- Where it lives: `decision_history_page.dart:170-172`
- How/why it could happen: A `FilePicker.saveFile` `PlatformException` goes to `PreferencesApi.message`, which blames the network. A cancel shows nothing, which is fine.
- How and where to fix it: Catch the save error separately and show a save-specific message.

[LOW] Untested paths
- Where it lives: `decision_history_page.dart` `_delete` and `_export`
- How/why it could happen: The optimistic delete revert, bulk delete and export failure are never tested.
- How and where to fix it: Add widget tests with a fake API.

## Known and left out

- Preferensi and Riwayat have no back arrow when pushed (Jonathan was told).
- The decisions list, decision options and CSV export have no page limit (Jonathan was told).
