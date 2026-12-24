# NELSA LAUNDRY — Customer Android App + Admin Web

Blue/white laundry ordering starter with customer screens, tracking, and a separate responsive admin dashboard.

## What is included
- Android customer app shell (Java 17 + WebView)
- Customer UI: sign in/register, home, services, booking, order history, order tracking, profile
- Admin web dashboard: admin sign-in, order list, status changes, payment verification, revenue totals
- Supabase SQL schema, Auth profile trigger, sample services, and Row Level Security policies
- Cash and manual QRIS confirmation-reference workflow

## Setup
1. Create a Supabase project.
2. Run all of `supabase/schema.sql` in Supabase SQL Editor.
3. Set `SUPABASE_URL` and `SUPABASE_ANON_KEY` in `web/js/config.js`.
4. Copy the same values into `android/app/src/main/assets/js/config.js` (the Android app uses its bundled copy).
5. Enable Email/Password in Supabase Authentication.
6. Register the first account through the customer app, then promote it to admin in SQL Editor:
   ```sql
   update public.profiles set role='admin' where id='YOUR_AUTH_USER_UUID';
   ```
7. Serve the `web` folder on localhost (for example VS Code Live Server). Customer: `index.html`; admin: `admin.html`. Both must be on the same origin if you want to share the browser's Supabase session.
8. Open the `android` folder in Android Studio, sync Gradle, run on a device, then choose Build > Build Bundle(s) / APK(s) > Build APK(s).

## Android build notes
- Install Android Studio, Android SDK Platform 35, and JDK 17.
- If Android Studio asks for a Gradle distribution, use a Gradle 8.9+ compatible with Android Gradle Plugin 8.7.3.
- The app loads bundled HTML/CSS/JS from Android assets. It needs internet access for Supabase and the Supabase JS module CDN.

## Payment limitation
Cash is recorded as cash. QRIS is a manual workflow: customer submits a payment reference and admin checks the merchant account/bank evidence before marking it paid. No payment gateway is connected, and this project must not be represented as automatic QRIS verification. For automated payment, connect a provider such as Xendit using a server-side Edge Function and verified webhook; never put a service-role or payment secret key in the app.

## Before real customer launch
- Replace demo service pricing and configure the shop's real QRIS instructions.
- Test registration, email confirmation, login, order creation, admin status changes, and payment verification on physical Android devices.
- Add a secure server-side pricing calculation (do not trust client totals), cancellation rules, pickup capacity, notification delivery, backups, privacy policy, and operational monitoring.
- Review RLS policies. Do not expose Supabase service-role keys in the client.

## Price list (from user-provided photo)
All 12 laundry services are seeded in `supabase/schema.sql` and fallback config, with prices per kg: Cuci Gosok Reguler 3 hari Rp8.000; Cuci Gosok 2 hari Rp8.500; Cuci Gosok 1 hari Rp9.000; Cuci Gosok Express 2 jam Rp10.000; Cuci Kering Lipat 2 hari Rp4.500; Cuci Kering Lipat 1 hari Rp5.000; Gosok 3 hari Rp4.000; Gosok 2 hari Rp4.500; Gosok 1 hari Rp5.000; Gosok Express 2 jam Rp6.000; Cuci Basah 1 hari Rp4.000; Cuci Basah 2 hari Rp3.500.
