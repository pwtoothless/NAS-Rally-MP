# Privacy Policy for NAS Rally

Last updated: December 24, 2026

This Privacy Policy describes the policies and procedures of **Reign Rally LLC** ("Company", "We", "Us", or "Our") on the collection, use, and disclosure of Your information when You use the **NAS Rally** mobile applications and website (collectively, the "Service"), and tells You about Your privacy rights and how the law protects You.

We use Your Personal Data solely to provide, secure, and improve the Service. By creating an account or using the Service, You agree to the collection and use of information in accordance with this Privacy Policy.

---

## Definitions
- **Account** means a unique account created for You to access Our Service.
- **Application** refers to NAS Rally, the mobile and web software provided by Reign Rally LLC.
- **Company** refers to Reign Rally LLC, 4628 S 254th St, Kent, WA 98032, United States.
- **Device** means any mobile phone, tablet, or computer used to access the Service.
- **Personal Data** is any information that relates to an identified or identifiable individual.
- **Service** refers to the NAS Rally Applications and Website (`https://web-nas-rally.mayflower-paradise.us/`).
- **Service Provider** means a third-party company or infrastructure provider that processes data on Our behalf to operate the Service.
- **You** means the individual accessing or using the Service (who must be at least 16 years old).

---

## Information We Collect

### 1. Account & Profile Information
When You register or update Your profile, We collect information You voluntarily provide:
- **Required**: Email address, display name (first and last name), and authentication credentials.
- **Optional**: Phone number, Instagram handle, car model, biography, theme preference, and profile photograph.

### 2. Identity Verification (Government-Issued ID)
To participate in physical automotive rallies, confirm driver eligibility, and enforce safety and liability requirements, You may capture or upload a photograph of Your driver's license or government-issued ID using Your device's camera or photo library.
- ID images are stored securely in private access-controlled cloud storage and are restricted to authorized rally Administrators for registration verification.

### 3. Rally Participation, Waivers & Community Content
- **Rally Activity**: Rally join requests, confirmed rally participation, and optional exports to Your device calendar (write-only calendar access when requested by You).
- **Digital Waivers**: Electronic waiver signatures, including Your typed full name and signature timestamp (`signed_at`), retained as legal proof of liability waiver execution.
- **Group Chat & Moderation**: Messages, read receipts, user-submitted content reports, and user block lists.

### 4. Device & Technical Data
- **Push Notification Tokens**: Apple Push Notification service (APNs) and Firebase Cloud Messaging (FCM) device tokens used solely to deliver rally and chat notifications.
- **Local Storage / Essential Session Data**: Native local storage (`UserDefaults`, Android SharedPreferences/files) and browser storage (`localStorage` on the Web app) used strictly for authentication sessions, theme settings, and offline image/summary caching. **We do not use advertising cookies, third-party ad trackers, or web beacons, and We do not collect GPS or device location data.**

---

## How We Use Your Information & Third-Party Service Providers

We use Personal Data strictly to:
- Create and authenticate Your Account and manage rally registrations.
- Verify Your eligibility for physical rally events via submitted ID documents and signed waivers.
- Operate real-time rally group chats, unread indicators, and push notifications.
- Enforce community safety (profanity filtering, user blocking, and reviewing reported content/abuse).
- Maintain legal and liability records (signed waivers).

We share data only with essential infrastructure Service Providers acting on Our behalf:
- **Supabase** (self-hosted / cloud infrastructure at `api-nas-rally.mayflower-paradise.us`) for authentication, Postgres database storage, real-time messaging, and encrypted object storage.
- **Google Firebase Cloud Messaging (FCM) & Apple APNs** for delivering mobile push notifications.
- **OpenRouter (Third-Party AI Processing)**: When **AI Summaries** are enabled, recent rally announcement/chat notification text is sent via Our `ai-summarization` Edge Function to **OpenRouter** to generate concise home-screen summaries. You can disable AI Summaries at any time in **Settings -> AI Summaries**.

We **never sell** Your Personal Data and **never** send SMS marketing messages.

---

## Data Retention & Account Deletion

You may permanently delete Your Account at any time inside the app via **Settings -> Danger Zone -> Delete Account**, or by submitting a request at `https://web-nas-rally.mayflower-paradise.us/delete-account` or emailing `info@nasrally.com`.

When You delete Your Account:
- **Immediately Deleted / Scrubbed**: Your authentication credentials (`auth.users`), email address, phone number, Instagram handle, car model, bio, profile picture, government-issued ID image, push notification tokens, rally requests, rally memberships, chat group memberships, and block list are **permanently deleted or scrubbed** (your profile display name is anonymized to `"Deleted User"`).
- **Retained Strictly for Legal Compliance**: Signed digital waiver records (`waiver_id`, `signed_name`, and `signed_at` timestamp) are retained only as required to preserve legally binding liability waiver records for events You attended.
- Residual encrypted infrastructure backups expire automatically on their routine rotation schedule.

---

## Children's and Minors' Privacy
The Service is intended for users aged **16 and older**. We do not knowingly collect Personal Data from anyone under the age of 16. If You believe a minor under 16 has provided Personal Data, please contact Us at `info@nasrally.com` so We can remove it promptly. Where local law requires parental consent above age 16, such consent is required.

---

## Security & International Transfers
We protect Personal Data using HTTPS/TLS encryption in transit, row-level security (RLS) policies, and private storage buckets for sensitive ID documents. No method of transmission or storage is 100% secure, so We cannot guarantee absolute security. Your data may be processed in the United States or other jurisdictions where Our Service Providers operate.

---

## Changes to This Privacy Policy
We may update this Privacy Policy from time to time. Changes become effective when posted on this page with an updated "Last updated" date.

---

## Contact Us
If You have any questions, privacy requests, or abuse/content moderation reports, please contact Us:
- **Email**: info@nasrally.com
- **Phone**: 206-861-3047
- **Address**: Reign Rally LLC, 4628 S 254th St, Kent, WA 98032, United States
