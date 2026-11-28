# Supabase security audit findings — 2026-11-28

Source: user-exported Supabase audit CSVs and user-confirmed SQL changes and tests. This report is based on exported results and user-provided execution confirmations, not a live database connection.

## Confirmed findings

### 1. Account-closure fields are not present
The exported `public.profiles` columns are: `id`, `role`, `display_name`, `username`, `bio`, `avatar_url`, `created_at`, `discipline`.
There is no `account_status` or `closed_at`. The proposed account-closure migration has therefore not been applied in the database snapshot.

### 2. Current creator write policies do not check account status
The exported policies for `wall_posts` and `wall_post_media` authorize INSERT/UPDATE/DELETE mainly by checking `creator_id = auth.uid()`. Since no account-status field exists, these policies cannot enforce the planned closed-account restriction.

### 3. Storage read policy was broader than its name; narrow correction applied and verified
The original `storage.objects` policy named `Anyone can view public post media files` checked the bucket id and whether an entry existed in `wall_post_media` with `m.media_url = objects.name`. It did not check the parent post's visibility.

The user supplied a sample `media_url` value in the form `<creator_id>/<post_id>/<filename>`, matching the expected object-path structure. The exported `wall_post_media` SELECT policy allowed the creator's own media or media whose parent post was `PUBLIC` or `SCHEDULED` with `scheduled_at <= now()`. The `wall_posts` SELECT policy used the same visibility conditions, plus creator ownership.

The user executed a replacement policy on `storage.objects`. The new `Anyone can view public post media files` policy:
- is limited to bucket `wall media`;
- joins `public.wall_post_media` to `public.wall_posts` using the media row's `post_id`;
- permits reads through this policy only for `PUBLIC` posts or `SCHEDULED` posts whose `scheduled_at` is at or before `now()`.

The user confirmed successful execution. A subsequent query of `pg_policies` returned the updated policy definition with the join and visibility checks, confirming that the policy is stored in PostgreSQL.

The separate `Creators view own media` policy was retained, as were the creator upload, update, and delete policies. No posts, media rows, storage objects, or user accounts were deleted or changed by this policy update.

**Remaining verification:** the policy definition has been verified, but end-to-end anonymous download behavior has not yet been tested. Test that an anonymous visitor can load a public post's image and cannot load a private post's image. Also retest that the creator can still view their own private-post media.

### 4. Extra table privileges are granted
The export shows `TRUNCATE`, `TRIGGER`, and `REFERENCES` privileges for `anon` and/or `authenticated` on several public tables. These are not needed by the browser app's normal CRUD flows. Review effective grants and revoke unnecessary privileges, especially `TRUNCATE`, from API roles. Do not apply a blanket revoke until default privileges and required app operations have been checked.

### 5. RLS status
The separate RLS-status export confirms RLS is enabled on `profiles`, `wall_posts`, `wall_post_media`, `wall_post_interactions`, and `storage.objects`. `relforcerowsecurity` is false for all five. This is not automatically a vulnerability; FORCE RLS has separate effects and should not be enabled blindly.

### 6. Registration trigger and function
- `on_auth_user_created` exists on `auth.users`, AFTER INSERT, calling `public.handle_new_user()`.
- The exported function definition shows `SECURITY DEFINER` enabled and `search_path = ''`.
- The function uses schema-qualified references (`public.profiles`, `public.user_role`) and inserts the new user's id, display name, role and discipline.
- It assigns `CREATOR` only when the submitted metadata role is exactly CREATOR (case-insensitive); otherwise it assigns `CUSTOMER`. It does not assign ADMIN from metadata.
- The owner is `postgres`; the exported explicit ACL (`proacl`) is NULL.
- The initial effective-privilege export reported EXECUTE = true for `anon`, `authenticated`, `postgres`, `service_role`, and `supabase_auth_admin`.
- A NULL ACL was consistent with PostgreSQL's default function ACL, which commonly grants EXECUTE to PUBLIC.
- The narrow migration in `docs/PROPOSED_RESTRICT_HANDLE_NEW_USER_EXECUTE.sql` was subsequently applied by the user in Supabase. The post-change CSV confirmed `postgres = true` and `anon`, `authenticated`, `service_role`, and `supabase_auth_admin = false`.
- The user then registered a new test account with role CUSTOMER. The subsequent query of `public.profiles` showed a newly created row with role `CUSTOMER` and timestamp `2026-11-28 14:58:54.288246+00`. This supports that the existing `auth.users` trigger continued creating profiles after PUBLIC EXECUTE was revoked.
- No trigger drop/recreation was performed. No user/profile/post/media deletion was part of this change.

## Important limits of these exports and confirmations

- They do not show effective inherited/schema-level privileges or default privileges.
- The media sample confirms the path format for the supplied row, not every stored media row.
- The storage policy definition is verified, but anonymous download behavior has not yet been tested end-to-end.
- They do not show all ACL paths and role memberships.
- They are point-in-time exports; they are not a live connection.

## Safe next checks

1. Test anonymous access to a public-post media object and confirm that a private-post media object is denied.
2. Confirm a creator can still view their own media attached to a private post.
3. Review effective grants and default privileges before revoking unnecessary API-role privileges.
4. Review account-status enforcement and plan a safe account-closure implementation.
5. After review, retest public media, private posts, profile editing, creator uploads, likes, and saved posts.

## Safety status

The function EXECUTE hardening migration was applied by the user in Supabase and its post-checks passed. A new CUSTOMER registration test also produced a corresponding `public.profiles` row.

The storage read-policy correction was applied by the user and its stored definition was verified through `pg_policies`. End-to-end anonymous and creator media-access tests remain pending.

No profiles, posts, media, storage objects, or auth users were deleted. No other SQL changes are confirmed by the evidence in this report.
