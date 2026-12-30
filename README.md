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
