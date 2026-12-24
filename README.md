# Glasagne

A lasagne rating app for Glasgow and the surrounding areas.

- `index.html` is the whole app, `config.js` holds the public Supabase address and key.
- `schema.sql` sets up the database. Ratings can only be read or changed with the secret code in the owner's link. Never commit that code or a Supabase secret key.
- `.github/workflows/keep-awake.yml` contacts the database three times a week so that the free project is not paused.
