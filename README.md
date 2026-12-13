# New Horizons Science Academy — PWA Starter

This is the **first-version interactive front-end prototype** for New Horizons Science Academy.

## Included in this release

- Responsive, installable PWA shell
- Academy branding and contact details
- Admin, teacher, student and parent portal previews
- Role-based navigation preview
- Admission form with required student B-Form number
- No student photo field or photo upload
- Demo student directory and search
- Demo Google Meet class scheduling form
- PWA manifest and service worker
- Supabase database schema starter in `supabase/schema.sql`

## Important: prototype versus production

This version is a front-end prototype. The role selector is a **demo preview**, not real authentication. Demo records are held in page memory and are not securely stored. Do not enter real student personal information or real payment details in this version.

Google Meet URLs entered in the prototype are not sent to students and there is no live Meet API integration yet. Production access must be protected by authenticated accounts and database permissions.

## Run locally

You need Node.js installed.

```bash
npx serve .
```

Open the local URL shown by the command. For PWA installation, use HTTPS or localhost. You can also use VS Code Live Server.

## Production implementation sequence

1. Create a Supabase project.
2. Run `supabase/schema.sql` in the Supabase SQL Editor.
3. Configure Supabase Auth and verify email / password reset.
4. Add the project URL and anon key to a secure deployment environment.
5. Connect the app to Supabase using the official JavaScript client.
6. Implement real invitations and role assignment; never let users choose their own privileged role.
7. Implement parent-child linking with admin approval.
8. Add private file storage, fee ledger, attendance, tests and results.
9. Add Google Calendar / Meet creation workflow or a controlled teacher-entered Meet URL workflow.
10. Test row-level security with separate admin, teacher, student and parent accounts before launch.

## Suggested initial capacity

Design for 1,000 active student accounts, with room to scale. Actual capacity and operating cost depend on file storage, video usage, database queries and traffic. Google Meet carries the live video rather than this app hosting video streams.

## Academy profile

- Name: New Horizons Science Academy
- Slogan: A Promise for The Best Future
- Location: Gujrat, Punjab, Pakistan
- Email: newhorizon427s@gmail.com
- Phone: +92 318 7217877

## Next development milestone

Connect Supabase Auth and database, replace demo role switching with secure sign-in, and implement the first real workflows: admission approval, student records, teacher assignments and parent-child account linking.
