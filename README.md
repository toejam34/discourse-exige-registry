# Exige Discourse Registry

Minimal vehicle registry for exiges.com's Discourse forum — build number, LHD/RHD, notes and owner only.

## What it provides

- Public registry directory at `/registry`
- Search by owner (username), build number and notes
- Filter by LHD / RHD
- Sort by owner, build number, LHD / RHD, engine or colour by clicking the column heading
- Registered members can add their own car when `exige_registry_allow_all_users_to_add` is enabled
- Registering a build number that is listed as Unclaimed claims that entry instead of adding a second one
- Owners and administrators can edit/remove entries
- A plain HTML version of the directory for search engines, so the listed cars can be found on Google
- Light/dark theme-friendly styling

## Fields

- **Owner** — set automatically from the logged-in forum account (not free text)
- **Build Number**
- **LHD / RHD**
- **Engine**
- **Colour**
- **Notes**

## Changing the engine and colour choices

In the admin panel, open the plugin's settings (search the settings for
`exige_registry`) and edit **exige registry engine options** or **exige registry
colour options**. New choices appear in the registry's form and filters after a
page refresh; no rebuild is needed.

Cars already registered with a choice you remove keep it. Renaming a choice does
not rename it on existing cars.

## Showing the forum's Instagram posts

New posts from the forum's own Instagram account can be added to one topic. Each
is shown through Instagram, with its caption, so nothing is copied to the forum
and owners credited in the caption keep their credit. This part is based on
[discourse-instagram-feed](https://github.com/toejam34/discourse-instagram-feed).
It is off until you turn it on.

1. The Instagram account must be a Business or Creator account.
2. Make an access token for it with a Meta app. An app that reads only your own
   account needs no review by Meta. Both kinds of token work:
   - **Unified Login / system user** tokens. Give the token the
     `instagram_basic` permission and access to the Instagram account, and set it
     never to expire.
   - **Instagram Login** tokens, which begin with `IG`. The forum renews these
     every week.
3. In the admin panel, search the settings for `exige_instagram`. Enter the token,
   choose a category and turn on **exige instagram enabled**.

The forum looks for new posts every 30 minutes. The topic is made with the first
posts, and you can move or rename it. If something needs fixing, such as a token
that Instagram refuses, the admins get a message.

Instagram may set its own cookies for people who view the topic.

## Install from GitHub

Add the plugin to the Discourse container's `app.yml` under `hooks.after_code`:

```yaml
hooks:
  after_code:
    - exec:
        cd: $home/plugins
        cmd:
          - git clone https://github.com/toejam34/discourse-exige-registry.git
```

Rebuild the app container:

```bash
./launcher rebuild app
```

Replace `app` with your actual Discourse container name if different.

## API smoke tests

After rebuilding:

```text
https://exiges.com/registry.json
https://exiges.com/registry
```

`/registry` is the Ember frontend route; `/registry.json` is the JSON endpoint.
