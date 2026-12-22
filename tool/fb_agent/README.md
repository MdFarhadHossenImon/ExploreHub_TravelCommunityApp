# ExploreHub Facebook Page agent

Writes one Bangla post a day (about 7:17 PM Bangladesh time) and publishes it to one Facebook Page. It runs on GitHub Actions, which is free for a public repository, and writes with the Gemini API free tier.

| Day | Post |
|---|---|
| Mon, Thu | A place in Bangladesh, from the app's own places, with photo |
| Wed, Sat | A place abroad, with photo |
| Tue | Travel tip |
| Fri | An ExploreHub feature |
| Sun | A question for followers |

**Safe by default.** It only previews until you set `FB_AGENT_MODE` to `live`. It stops if the token belongs to any other Page, does not post twice for the same day, and drops an AI draft that contains a number missing from the facts. Photos are used only when their Wikimedia licence allows it, with credit in the post.

It does not reply to comments or messages.

## Setup

### 1. Gemini key (free, optional)
Make a key at <https://aistudio.google.com/apikey>. No card is needed. Without a key the agent uses its built-in text.

### 2. Facebook Page token
1. At <https://developers.facebook.com/apps>, create an app with the use case **Manage everything on your Page**. Use the Facebook account that manages the Page.
2. In the app's **Settings > Basic**, set the privacy policy URL to `https://mdfarhadhossenimon.github.io/ExploreHub_TravelCommunityApp/privacy.html`, add an icon and a category, then **publish** the app (Live mode). While the app is in Development mode, only you can see its posts.
3. Open the [Graph API Explorer](https://developers.facebook.com/tools/explorer/), choose your app, add the permissions `pages_show_list`, `pages_read_engagement` and `pages_manage_posts` (also `business_management` if the Page is in a business portfolio), and press **Generate Access Token**. Choose only the ExploreHub Page.
4. Paste that token in the [Access Token Debugger](https://developers.facebook.com/tools/debug/accesstoken/) and press **Extend Access Token**. Copy the new token.
5. Back in the Explorer, put the new token in the token box and run `me/accounts`. Copy the Page's `id` and `access_token`.
6. Check the Page token in the debugger: **Expires** should say *Never*.

### 3. GitHub
In [Settings > Secrets and variables > Actions](https://github.com/MdFarhadHossenImon/ExploreHub_TravelCommunityApp/settings/secrets/actions):

- **Secrets:** `FB_PAGE_TOKEN`, `GEMINI_API_KEY`
- **Variables:** `FB_PAGE_ID`, and later `FB_AGENT_MODE`

Never put the token in a file, a chat or an issue. This repository is public.

### 4. Try it, then switch it on
In [Actions > Facebook Page agent](https://github.com/MdFarhadHossenImon/ExploreHub_TravelCommunityApp/actions/workflows/facebook-agent.yml), press **Run workflow** with `preview` and read the post in the run summary. Run it once with `live` (it writes a new draft, so the words can differ). If the post looks right on the Page, set `FB_AGENT_MODE` to `live`.

To post something of your own, choose `custom` and type what it should say. To stop the agent, set `FB_AGENT_MODE` to `preview`.

## If it stops
- **Token expired or revoked** (after a password change, for example): repeat step 2 from part 3.
- **No activity in the repository for 60 days:** GitHub turns scheduled runs off. Turn them on again on the Actions page.

Edit the weekly plan, tips, questions and countries in `content.json`. Tests: `python3 -m unittest discover -s tool/fb_agent`.
